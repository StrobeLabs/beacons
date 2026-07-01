// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import {IGroupFn} from "../../../interfaces/IGroupFn.sol";
import {INT_WAD, WAD} from "../../../libraries/Constants.sol";
import {FixedPointMathLib} from "solady/utils/FixedPointMathLib.sol";
import {SafeCastLib} from "solady/utils/SafeCastLib.sol";

/// @title DiscreteAllocation
/// @notice A group function that calculates z-space indices by only incrementing the index of the winning class.
/// @dev The prediction array should be at least 2 elements long. Each element should be scaled by WAD. The irrelevant
///      class is treated as the 0th index. When DECAY == WAD, reverts if the irrelevant class is highest.
contract DiscreteAllocation is IGroupFn {
    using FixedPointMathLib for *;
    using SafeCastLib for *;

    /// @notice Thrown when number of classes < 2.
    error InvalidNumClasses();
    /// @notice Thrown when classProbs do not sum to WAD.
    error InvalidClassProbsSum();
    /// @notice Thrown when any classProb is zero or greater than or equal to WAD.
    error InvalidClassProb();
    /// @notice Thrown when sigmaBase == 0.
    error InvalidSigmaBase();
    /// @notice Thrown when scaleFactor == 0.
    error InvalidScaleFactor();
    /// @notice Thrown when decay is zero or greater than WAD.
    error InvalidDecay();

    /// @notice The number of indices in the family.
    uint256 public immutable NUM_CLASSES;
    /// @notice The number of relevant classes in the family.
    uint256 public immutable NUM_RELEVANT_CLASSES;
    /// @notice Decay factor. Scaled by WAD.
    int256 public immutable DECAY;

    /// @notice Pre-computed update magnitudes for each class.
    uint256[] public updateMagnitudes;

    /// @dev All parameters are scaled by WAD.
    constructor(uint256[] memory classProbs, uint256 sigmaBase, uint256 scaleFactor, uint256 decay) {
        NUM_CLASSES = classProbs.length;
        NUM_RELEVANT_CLASSES = NUM_CLASSES - 1;

        if (NUM_CLASSES < 2) revert InvalidNumClasses();
        if (sigmaBase == 0) revert InvalidSigmaBase();
        if (scaleFactor == 0) revert InvalidScaleFactor();
        if (decay == 0 || decay > WAD) revert InvalidDecay();

        DECAY = decay.toInt256();

        uint256 probSum;
        for (uint256 i; i < NUM_CLASSES; i++) {
            if (classProbs[i] == 0 || classProbs[i] >= WAD) revert InvalidClassProb();
            probSum += classProbs[i];
        }

        if (probSum != WAD) revert InvalidClassProbsSum();

        // scaledSigmaBase = sigmaBase * scaleFactor
        uint256 scaledSigmaBase = sigmaBase.mulWad(scaleFactor);

        updateMagnitudes = new uint256[](NUM_RELEVANT_CLASSES);
        for (uint256 i; i < NUM_RELEVANT_CLASSES; i++) {
            // inverse-weight the winner by its unconditional baseline probability: updateMag = scaledSigmaBase / classProb.
            // This equalizes the EXPECTED z-space movement per class (classProb * updateMag == scaledSigmaBase), but NOT
            // the expected allocation once a nonlinear group transform is applied. Softmax is nonlinear, so equal expected
            // z-updates do not cancel in price space (E[softmax(z + dz)] != softmax(z + E[dz])). Under DiscreteAllocation +
            // Softmax, expect a systematic drift toward common (high-baseline) classes even on a perfectly calibrated
            // stream. Restrict the class-probability / steepness ranges to where the drift is negligible, or use a group
            // function calibrated to be a martingale directly in allocation space.
            updateMagnitudes[i] = scaledSigmaBase.divWad(classProbs[i + 1]);
        }
    }

    /// @inheritdoc IGroupFn
    function zSpaceIndices(int256[] memory oldZSpaceIndices, uint256[] memory prediction)
        external
        view
        returns (int256[] memory)
    {
        if (prediction.length != NUM_CLASSES) revert InvalidPredictionLength();

        // find the max prediction value and index.
        // Tie semantics (intentional, documented bias): the strict `>` comparison and the index-0
        // seed mean exact ties deterministically resolve to the lowest-index class. A tie that
        // includes the irrelevant class (index 0) therefore keeps the irrelevant class (decay-only).
        (uint256 maxVal, uint256 maxIdx) = (prediction[0], 0);
        for (uint256 i = 1; i < NUM_CLASSES; i++) {
            if (prediction[i] > maxVal) {
                maxVal = prediction[i];
                maxIdx = i;
            }
        }

        // decay all zs if DECAY < 1; otherwise skip to save gas
        if (DECAY != INT_WAD) {
            for (uint256 i; i < NUM_RELEVANT_CLASSES; i++) {
                oldZSpaceIndices[i] = DECAY.sMulWad(oldZSpaceIndices[i]);
            }
        }

        // an irrelevant winner (maxIdx == 0) carries no allocation signal: decay-only, never revert.
        // only bump the winner's z when a relevant class wins (a true no-op when DECAY == WAD).
        if (maxIdx != 0) {
            uint256 winner = maxIdx - 1;
            oldZSpaceIndices[winner] += updateMagnitudes[winner].toInt256();
        }

        return oldZSpaceIndices;
    }
}
