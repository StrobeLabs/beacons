// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import {IGroupFn} from "../../../interfaces/IGroupFn.sol";
import {WAD} from "../../../libraries/Constants.sol";
import {FixedPointMathLib} from "solady/utils/FixedPointMathLib.sol";
import {SafeCastLib} from "solady/utils/SafeCastLib.sol";

/// @title ContinuousAllocation
/// @notice A group function that calculates a set of z-space index updates for a continuous constant-sum index family.
/// @dev The prediction array should be at least 2 elements long. Each element should be scaled by WAD. The irrelevant
///      class is treated as the 0th index.
contract ContinuousAllocation is IGroupFn {
    using FixedPointMathLib for *;
    using SafeCastLib for *;

    /// @notice Thrown when the number of classes < 2.
    error InvalidNumClasses();
    /// @notice Thrown when classProbs do not sum to WAD.
    error InvalidClassProbsSum();
    /// @notice Thrown when any classProb is zero or greater than or equal to WAD.
    error InvalidClassProb();
    /// @notice Thrown when sigmaBase == 0.
    error InvalidSigmaBase();
    /// @notice Thrown when scaleFactor == 0.
    error InvalidScaleFactor();

    /// @notice The number of indices in the family.
    uint256 public immutable NUM_CLASSES;
    /// @notice The number of relevant classes in the family.
    uint256 public immutable NUM_RELEVANT_CLASSES;
    /// @notice The base volatility scaled by scaleFactor. Scaled by WAD.
    int256 public immutable SCALED_SIGMA_BASE;

    /// @notice Pre-computed normalized baseline probabilities for each class. Scaled by WAD.
    int256[] public normClassProbs;

    /// @dev All parameters are scaled by WAD.
    constructor(uint256[] memory classProbs, uint256 sigmaBase, uint256 scaleFactor) {
        NUM_CLASSES = classProbs.length;
        NUM_RELEVANT_CLASSES = NUM_CLASSES - 1;

        if (NUM_CLASSES < 2) revert InvalidNumClasses();
        if (sigmaBase == 0) revert InvalidSigmaBase();
        if (scaleFactor == 0) revert InvalidScaleFactor();

        uint256 probSum;
        for (uint256 i; i < NUM_CLASSES; ++i) {
            if (classProbs[i] == 0 || classProbs[i] >= WAD) revert InvalidClassProb();
            probSum += classProbs[i];
        }

        if (probSum != WAD) revert InvalidClassProbsSum();
        // after checks on probs, remove the irrelevant class prob to get sum used for normalization
        probSum -= classProbs[0];
        SCALED_SIGMA_BASE = sigmaBase.mulWad(scaleFactor).toInt256();

        normClassProbs = new int256[](NUM_RELEVANT_CLASSES);
        for (uint256 i; i < NUM_RELEVANT_CLASSES; i++) {
            normClassProbs[i] = classProbs[i + 1].divWad(probSum).toInt256();
        }
    }

    /// @inheritdoc IGroupFn
    function zSpaceIndices(int256[] memory oldZSpaceIndices, uint256[] memory prediction)
        external
        view
        returns (int256[] memory)
    {
        if (prediction.length != NUM_CLASSES) revert InvalidPredictionLength();

        // sum of predictions excluding the irrelevant class
        uint256 predSum;
        for (uint256 i = 1; i < NUM_CLASSES; i++) {
            predSum += prediction[i];
        }

        for (uint256 i; i < NUM_RELEVANT_CLASSES; i++) {
            // normalized prediction = prediction / predSum
            uint256 normPred = prediction[i + 1].divWad(predSum);
            // z-space index update = scaledSigmaBase * (normalized prediction - normalized baseline probability)
            oldZSpaceIndices[i] += SCALED_SIGMA_BASE.sMulWad(normPred.toInt256() - normClassProbs[i]);
        }
        return oldZSpaceIndices;
    }
}
