// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { FixedPointMathLib } from "solady/src/utils/FixedPointMathLib.sol";
import { SafeCastLib } from "solady/src/utils/SafeCastLib.sol";

import { IGroupFn } from "../../../interfaces/IGroupFn.sol";

import { WAD } from "../../../libraries/Constants.sol";

/// @title ContinuousAllocation
/// @notice Moves each relevant class index by the difference between its predicted and baseline shares.
/// @dev Predictions contain at least two WAD-scaled scores. The first score belongs to the irrelevant class.
contract ContinuousAllocation is IGroupFn {
    using FixedPointMathLib for *;
    using SafeCastLib for *;

    /// @notice The prediction needs at least two classes.
    error InvalidNumClasses();
    /// @notice The baseline probabilities must sum to WAD.
    error InvalidClassProbsSum();
    /// @notice Each baseline probability must be greater than zero and less than WAD.
    error InvalidClassProb();
    /// @notice sigmaBase must be nonzero.
    error InvalidSigmaBase();
    /// @notice scaleFactor must be nonzero.
    error InvalidScaleFactor();
    /// @notice Decay must be greater than zero and at most WAD.
    error InvalidDecay();

    /// @notice The class count, including the irrelevant class.
    uint256 public immutable NUM_CLASSES;
    /// @notice The class count excluding the irrelevant class.
    uint256 public immutable NUM_RELEVANT_CLASSES;
    /// @notice Base volatility times the scale factor, expressed in WAD.
    int256 public immutable SCALED_SIGMA_BASE;
    /// @notice Decay factor, scaled by WAD.
    int256 public immutable DECAY;

    /// @notice Baseline probabilities conditional on relevance, scaled by WAD.
    int256[] public normClassProbs;

    /*//////////////////////////////////////////////////////////////////////////
                                   CONSTRUCTOR
    //////////////////////////////////////////////////////////////////////////*/

    /// @notice Stores baseline probabilities conditional on relevance and sets the update size and decay.
    /// @param classProbs The baseline distribution including the irrelevant class at index zero, scaled by 1e18.
    /// @param sigmaBase The base per-report volatility, scaled by 1e18.
    /// @param scaleFactor The multiplier applied to base volatility, scaled by 1e18.
    /// @param decay The fraction of prior state to retain per accepted report, scaled by 1e18.
    constructor(uint256[] memory classProbs, uint256 sigmaBase, uint256 scaleFactor, uint256 decay) {
        NUM_CLASSES = classProbs.length;
        NUM_RELEVANT_CLASSES = NUM_CLASSES - 1;

        require(NUM_CLASSES >= 2, InvalidNumClasses());
        require(sigmaBase != 0, InvalidSigmaBase());
        require(scaleFactor != 0, InvalidScaleFactor());
        require(decay != 0 && decay <= WAD, InvalidDecay());

        DECAY = decay.toInt256();

        uint256 probSum;
        for (uint256 i; i < NUM_CLASSES; i++) {
            require(classProbs[i] != 0 && classProbs[i] < WAD, InvalidClassProb());
            probSum += classProbs[i];
        }

        require(probSum == WAD, InvalidClassProbsSum());
        // Normalize the baseline over relevant classes only.
        probSum -= classProbs[0];
        SCALED_SIGMA_BASE = sigmaBase.mulWad(scaleFactor).toInt256();

        normClassProbs = new int256[](NUM_RELEVANT_CLASSES);
        for (uint256 i; i < NUM_RELEVANT_CLASSES; i++) {
            normClassProbs[i] = classProbs[i + 1].divWad(probSum).toInt256();
        }
    }

    /*//////////////////////////////////////////////////////////////////////////
                               COMPONENT INTERFACE
    //////////////////////////////////////////////////////////////////////////*/

    /// @inheritdoc IGroupFn
    function zSpaceIndices(
        int256[] memory oldZSpaceIndices,
        uint256[] memory prediction
    )
        external
        view
        override
        returns (int256[] memory)
    {
        require(prediction.length == NUM_CLASSES, InvalidPredictionLength());

        // For a WAD-scaled distribution, the relevant scores sum to at most WAD.
        uint256 predSum;
        for (uint256 i = 1; i < NUM_CLASSES; i++) {
            predSum += prediction[i];
        }

        // A report with no relevant scores only applies decay.
        if (predSum == 0) {
            for (uint256 i; i < NUM_RELEVANT_CLASSES; i++) {
                oldZSpaceIndices[i] = DECAY.sMulWad(oldZSpaceIndices[i]);
            }
            return oldZSpaceIndices;
        }

        for (uint256 i; i < NUM_RELEVANT_CLASSES; i++) {
            uint256 normPred = prediction[i + 1].divWad(predSum);
            // For the same conditional split, halving the relevant mass halves the directional change.
            int256 delta =
                SCALED_SIGMA_BASE.sMulWad(normPred.toInt256() - normClassProbs[i]).sMulWad(predSum.toInt256());
            oldZSpaceIndices[i] = DECAY.sMulWad(oldZSpaceIndices[i]) + delta;
        }

        return oldZSpaceIndices;
    }
}
