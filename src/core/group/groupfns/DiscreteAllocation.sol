// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import {IGroupFn} from "../../../interfaces/IGroupFn.sol";
import {WAD} from "../../../libraries/Constants.sol";
import {FixedPointMathLib} from "solady/utils/FixedPointMathLib.sol";
import {SafeCastLib} from "solady/utils/SafeCastLib.sol";

/// @title DiscreteAllocation
/// @notice A group function that calculates a set of z-space index updates for a discrete constant-sum index family.
/// @dev The prediction array should be at least 2 elements long. Each element should be scaled by WAD. The irrelevant
///      class is treated as the 0th index. Reverts if the irrelevant class is highest.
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
    /// @notice Thrown when the irrelevant class has the highest prediction value.
    error IrrelevantPrediction();

    /// @notice The number of indices in the family.
    uint256 public immutable NUM_CLASSES;
    /// @notice The number of relevant classes in the family.
    uint256 public immutable NUM_RELEVANT_CLASSES;

    /// @notice Pre-computed update magnitudes for each class.
    uint256[] public updateMagnitudes;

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

        // scaledSigmaBase = sigmaBase * scaleFactor
        uint256 scaledSigmaBase = sigmaBase.mulWad(scaleFactor);

        updateMagnitudes = new uint256[](NUM_RELEVANT_CLASSES);
        for (uint256 i; i < NUM_RELEVANT_CLASSES; i++) {
            // updateMag = scaledSigmaBase / classProb / probSum
            updateMagnitudes[i] = scaledSigmaBase.divWad(classProbs[i + 1]).divWad(probSum);
        }
    }

    /// @inheritdoc IGroupFn
    function zSpaceIndices(int256[] memory oldZSpaceIndices, uint256[] memory prediction)
        external
        view
        returns (int256[] memory)
    {
        if (prediction.length != NUM_CLASSES) revert InvalidPredictionLength();

        (uint256 maxVal, uint256 maxIdx) = (prediction[0], 0);
        for (uint256 i = 1; i < NUM_CLASSES; ++i) {
            if (prediction[i] > maxVal) {
                maxVal = prediction[i];
                maxIdx = i;
            }
        }

        if (maxIdx == 0) revert IrrelevantPrediction();

        // only the winning class is incremented
        // subtract 1 because the irrelevant class is not included in z-space indices
        oldZSpaceIndices[maxIdx - 1] += updateMagnitudes[maxIdx - 1].toInt256();
        return oldZSpaceIndices;
    }
}
