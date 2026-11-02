// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { FixedPointMathLib } from "solady/src/utils/FixedPointMathLib.sol";
import { SafeCastLib } from "solady/src/utils/SafeCastLib.sol";

import { IGroupFn } from "../../../interfaces/IGroupFn.sol";

import { INT_WAD, WAD } from "../../../libraries/Constants.sol";

/// @title DiscreteAllocation
/// @notice Decays the indices, then adds an increment if a relevant class wins.
/// @dev Predictions contain at least two WAD-scaled scores. The first score belongs to the irrelevant class.
/// An irrelevant winner only applies decay. With DECAY equal to WAD the indices stay unchanged.
contract DiscreteAllocation is IGroupFn {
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
    /// @notice A relevant class would exceed the maximum z-space increment per report.
    error UpdateMagnitudeTooLarge();

    /// @notice Maximum WAD-scaled increment for a winning class. Smaller increments limit drift after Softmax.
    /// The 0.02 cap targets less than 0.5% deviation from equal shares for the simulated class counts and decay rates.
    uint256 internal constant _MAX_UPDATE_MAGNITUDE = 0.02e18;

    /// @notice The class count, including the irrelevant class.
    uint256 public immutable NUM_CLASSES;
    /// @notice The class count excluding the irrelevant class.
    uint256 public immutable NUM_RELEVANT_CLASSES;
    /// @notice Decay factor, scaled by WAD.
    int256 public immutable DECAY;

    /// @notice The WAD-scaled increment for each relevant class when it wins.
    uint256[] public updateMagnitudes;

    /*//////////////////////////////////////////////////////////////////////////
                                   CONSTRUCTOR
    //////////////////////////////////////////////////////////////////////////*/

    /// @notice Sets the decay and computes each relevant class's increment.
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

        uint256 scaledSigmaBase = sigmaBase.mulWad(scaleFactor);

        updateMagnitudes = new uint256[](NUM_RELEVANT_CLASSES);
        for (uint256 i; i < NUM_RELEVANT_CLASSES; i++) {
            // Under the baseline distribution, classProb * updateMagnitude = scaledSigmaBase for every class.
            // The class-specific update variances still differ, so Softmax can produce unequal average allocations.
            updateMagnitudes[i] = scaledSigmaBase.divWad(classProbs[i + 1]);
            require(updateMagnitudes[i] <= _MAX_UPDATE_MAGNITUDE, UpdateMagnitudeTooLarge());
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

        // A tie goes to the lowest index. A tie with the irrelevant class applies only decay.
        (uint256 maxVal, uint256 maxIdx) = (prediction[0], 0);
        for (uint256 i = 1; i < NUM_CLASSES; i++) {
            if (prediction[i] > maxVal) {
                maxVal = prediction[i];
                maxIdx = i;
            }
        }

        // Skip multiplication when decay is one.
        if (DECAY != INT_WAD) {
            for (uint256 i; i < NUM_RELEVANT_CLASSES; i++) {
                oldZSpaceIndices[i] = DECAY.sMulWad(oldZSpaceIndices[i]);
            }
        }

        // Only a relevant winner receives an increment.
        if (maxIdx != 0) {
            uint256 winner = maxIdx - 1;
            oldZSpaceIndices[winner] += updateMagnitudes[winner].toInt256();
        }

        return oldZSpaceIndices;
    }
}
