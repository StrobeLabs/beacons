// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { FixedPointMathLib } from "solady/src/utils/FixedPointMathLib.sol";
import { SafeCastLib } from "solady/src/utils/SafeCastLib.sol";

import { IGroupFn } from "../../../interfaces/IGroupFn.sol";

import { WAD } from "../../../libraries/Constants.sol";

/// @title ContinuousAllocation
/// @notice A group function that calculates z-space indices by updating each index based on its prediction.
/// @dev The prediction array should be at least 2 elements long. Each element should be scaled by WAD. The irrelevant
/// class is treated as the 0th index.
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
    /// @notice Thrown when decay is zero or greater than WAD.
    error InvalidDecay();

    /// @notice The number of indices in the family.
    uint256 public immutable NUM_CLASSES;
    /// @notice The number of relevant classes in the family.
    uint256 public immutable NUM_RELEVANT_CLASSES;
    /// @notice The base volatility scaled by scaleFactor. Scaled by WAD.
    int256 public immutable SCALED_SIGMA_BASE;
    /// @notice Decay factor. Scaled by WAD.
    int256 public immutable DECAY;

    /// @notice Pre-computed normalized baseline probabilities for each class. Scaled by WAD.
    int256[] public normClassProbs;

    /*//////////////////////////////////////////////////////////////////////////
                                   CONSTRUCTOR
    //////////////////////////////////////////////////////////////////////////*/

    /// @notice Initializes ContinuousAllocation configuration.
    /// @dev All parameters are scaled by WAD.
    /// @param classProbs The baseline distribution including the irrelevant class at index zero, scaled by 1e18.
    /// @param sigmaBase The base per-report volatility parameter, scaled by 1e18.
    /// @param scaleFactor The multiplier applied to base volatility, scaled by 1e18.
    /// @param decay The fraction of prior state retained per accepted report, scaled by 1e18.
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
        // after checks on probs, remove the irrelevant class prob to get sum used for normalization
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

        // sum of predictions excluding the irrelevant class = total relevant mass.
        // predictions are a WAD-scaled distribution, so predSum <= WAD and the scaling below dampens.
        uint256 predSum;
        for (uint256 i = 1; i < NUM_CLASSES; i++) {
            predSum += prediction[i];
        }

        // no relevant mass => no directional movement; apply decay only (keeps the group update live)
        if (predSum == 0) {
            for (uint256 i; i < NUM_RELEVANT_CLASSES; i++) {
                oldZSpaceIndices[i] = DECAY.sMulWad(oldZSpaceIndices[i]);
            }
            return oldZSpaceIndices;
        }

        for (uint256 i; i < NUM_RELEVANT_CLASSES; i++) {
            // normalized prediction = prediction / predSum
            uint256 normPred = prediction[i + 1].divWad(predSum);
            // delta = scaledSigmaBase * (normalized prediction - normalized baseline) * relevant mass.
            // scaling by relevant mass dampens mostly-irrelevant predictions instead of moving the
            // index as hard as a fully-relevant one with the same conditional split.
            int256 delta =
                SCALED_SIGMA_BASE.sMulWad(normPred.toInt256() - normClassProbs[i]).sMulWad(predSum.toInt256());
            // z_new = decay * z_old + delta
            oldZSpaceIndices[i] = DECAY.sMulWad(oldZSpaceIndices[i]) + delta;
        }

        return oldZSpaceIndices;
    }
}
