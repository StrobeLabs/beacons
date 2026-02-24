// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import {IGroupFn} from "../../../interfaces/IGroupFn.sol";
import {WAD} from "../../../libraries/Constants.sol";
import {FixedPointMathLib} from "solady/utils/FixedPointMathLib.sol";
import {SafeCastLib} from "solady/utils/SafeCastLib.sol";

/// @title SimplexCGBM
/// @notice A group function that calculates a set of z-space index updates for a continuous constant-sum index family.
/// @dev The prediction array should be at least 2 elements long. Each element should be scaled by WAD. If the
///      irrelevant class is enabled, it is treated as the 0th index, and predictions are renormalized without it.
contract SimplexCGBM is IGroupFn {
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
    /// @notice The base volatility scaled by scaleFactor. Scaled by WAD.
    int256 public immutable SCALED_SIGMA_BASE;
    /// @notice Whether the family has an irrelevant class.
    bool public immutable HAS_IRRELEVANT_CLASS;

    /// @notice The baseline probabilities for each class. Scaled by WAD.
    uint256[] public classProbs;

    /// @dev All parameters are scaled by WAD.
    constructor(uint256[] memory classProbs_, uint256 sigmaBase, uint256 scaleFactor, bool hasIrrelevantClass) {
        NUM_CLASSES = classProbs_.length;

        if (NUM_CLASSES < 2) revert InvalidNumClasses();
        if (sigmaBase == 0) revert InvalidSigmaBase();
        if (scaleFactor == 0) revert InvalidScaleFactor();

        uint256 sum;
        for (uint256 i; i < NUM_CLASSES; ++i) {
            if (classProbs_[i] == 0 || classProbs_[i] >= WAD) revert InvalidClassProb();
            sum += classProbs_[i];
        }
        if (sum != WAD) revert InvalidClassProbsSum();

        SCALED_SIGMA_BASE = sigmaBase.mulWad(scaleFactor).toInt256();
        HAS_IRRELEVANT_CLASS = hasIrrelevantClass;

        classProbs = new uint256[](NUM_CLASSES);
        for (uint256 i; i < NUM_CLASSES; i++) {
            classProbs[i] = classProbs_[i];
        }
    }

    /// @inheritdoc IGroupFn
    function zSpaceIndices(int256[] memory oldZSpaceIndices, uint256[] memory prediction)
        external
        view
        returns (int256[] memory newZSpaceIndices)
    {
        if (prediction.length != NUM_CLASSES) revert InvalidPredictionLength();
        int256[] memory zDeltas = new int256[](NUM_CLASSES);

        // if no irrelevant class, compute deltas directly
        if (!HAS_IRRELEVANT_CLASS) {
            // delta[i] = scaledSigmaBase * (q[i] - p[i])
            for (uint256 i; i < NUM_CLASSES; i++) {
                int256 diff = prediction[i].toInt256() - classProbs[i].toInt256();
                zDeltas[i] = SCALED_SIGMA_BASE.sMulWad(diff);
            }
        } else {
            // renormalize predictions and classProbs excluding the irrelevant class (index 0)
            uint256 predSum;
            uint256 probSum;
            for (uint256 i = 1; i < NUM_CLASSES; i++) {
                predSum += prediction[i];
                probSum += classProbs[i];
            }

            // compute deltas with renormalized values for relevant classes
            for (uint256 i = 1; i < NUM_CLASSES; i++) {
                // renormalize: q'[i] = q[i] / predSum; p'[i] = p[i] / probSum
                uint256 qNorm = prediction[i].divWad(predSum);
                uint256 pNorm = classProbs[i].divWad(probSum);
                int256 diff = qNorm.toInt256() - pNorm.toInt256();
                zDeltas[i] = SCALED_SIGMA_BASE.sMulWad(diff);
            }
        }

        newZSpaceIndices = new int256[](NUM_CLASSES);
        for (uint256 i; i < NUM_CLASSES; i++) {
            newZSpaceIndices[i] = oldZSpaceIndices[i] + zDeltas[i];
        }
    }
}
