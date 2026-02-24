// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import {IGroupFn} from "../../../interfaces/IGroupFn.sol";
import {WAD} from "../../../libraries/Constants.sol";
import {FixedPointMathLib} from "solady/utils/FixedPointMathLib.sol";
import {SafeCastLib} from "solady/utils/SafeCastLib.sol";

/// @title GMDominance
/// @notice A group function that calculates z-space index updates using geometric mean dominance with dual EMAs.
/// @dev Uses fast EMA for recent attention and slow EMA for adaptive baseline. Dominance measures deviation
///      from baseline with the property that ∏ dominance_i = 1 (constant geometric mean). If the irrelevant
///      class is enabled, it is treated as the 0th index, and predictions are evidence-weighted.
contract GMDominance is IGroupFn {
    using FixedPointMathLib for *;
    using SafeCastLib for *;

    /// @notice Thrown when the number of classes < 2.
    error InvalidNumClasses();
    /// @notice Thrown when alpha == 0.
    error InvalidAlpha();
    /// @notice Thrown when decayFast > WAD.
    error InvalidDecayFast();
    /// @notice Thrown when decaySlow > WAD.
    error InvalidDecaySlow();
    /// @notice Thrown when decayFast >= decaySlow (fast should decay faster, i.e., smaller value).
    error InvalidDecayOrder();

    /// @notice The number of classes in predictions.
    uint256 public immutable NUM_CLASSES;
    /// @notice The number of relevant classes in the family.
    uint256 public immutable NUM_RELEVANT_CLASSES;
    /// @notice Pseudocount (prior mass). Scaled by WAD.
    uint256 public immutable ALPHA;
    /// @notice Fast EMA decay factor. Scaled by WAD.
    uint256 public immutable DECAY_FAST;
    /// @notice Slow EMA decay factor. Scaled by WAD.
    uint256 public immutable DECAY_SLOW;
    /// @notice Whether class 0 is irrelevant/outside.
    bool public immutable HAS_IRRELEVANT_CLASS;

    /// @notice Fast EMA state for each relevant class. Scaled by WAD.
    uint256[] public mFast;
    /// @notice Slow EMA state for each relevant class. Scaled by WAD.
    uint256[] public mSlow;

    /// @dev alpha, decayFast, decaySlow are scaled by WAD.
    constructor(uint256 numClasses, uint256 alpha, uint256 decayFast, uint256 decaySlow, bool hasIrrelevantClass) {
        if (numClasses < 2) revert InvalidNumClasses();
        if (alpha == 0) revert InvalidAlpha();
        if (decayFast > WAD) revert InvalidDecayFast();
        if (decaySlow > WAD) revert InvalidDecaySlow();
        if (decayFast >= decaySlow) revert InvalidDecayOrder();

        NUM_CLASSES = numClasses;
        ALPHA = alpha;
        DECAY_FAST = decayFast;
        DECAY_SLOW = decaySlow;
        HAS_IRRELEVANT_CLASS = hasIrrelevantClass;

        // initialize EMAs to zero for each relevant class
        NUM_RELEVANT_CLASSES = hasIrrelevantClass ? numClasses - 1 : numClasses;
        mFast = new uint256[](NUM_RELEVANT_CLASSES);
        mSlow = new uint256[](NUM_RELEVANT_CLASSES);
    }

    /// @inheritdoc IGroupFn
    function zSpaceIndices(int256[] memory, uint256[] memory prediction) external returns (int256[] memory) {
        if (prediction.length != NUM_CLASSES) revert InvalidPredictionLength();
        int256[] memory newZSpaceIndices = new int256[](NUM_CLASSES);

        // compute evidence-weighted observations
        uint256[] memory observations;
        if (HAS_IRRELEVANT_CLASS) {
            observations = new uint256[](NUM_RELEVANT_CLASSES);
            // weight = 1 - outside_prob (where outside is at index 0)
            uint256 weight = WAD - prediction[0];
            for (uint256 i = 1; i < NUM_CLASSES; i++) {
                observations[i - 1] = prediction[i].mulWad(weight);
            }
        } else {
            observations = prediction;
        }

        uint256[] memory mFastAlpha = new uint256[](NUM_RELEVANT_CLASSES);
        uint256[] memory mSlowAlpha = new uint256[](NUM_RELEVANT_CLASSES);
        uint256 slowSum;

        // update EMAs: M = decay * M + observations
        for (uint256 i; i < NUM_RELEVANT_CLASSES; i++) {
            uint256 newMFast = DECAY_FAST.mulWad(mFast[i]) + observations[i];
            uint256 newMSlow = DECAY_SLOW.mulWad(mSlow[i]) + observations[i];

            mFast[i] = newMFast;
            mSlow[i] = newMSlow;

            mFastAlpha[i] = newMFast + ALPHA;
            mSlowAlpha[i] = newMSlow + ALPHA;

            slowSum += mSlowAlpha[i];
        }

        for (uint256 i; i < NUM_RELEVANT_CLASSES; i++) {
            // M_normalized = (M_fast + alpha) / p where p = (M_slow + alpha) / slowSum
            // Simplified: M_normalized = (M_fast + alpha) * slowSum / (M_slow + alpha)
            uint256 mNorm = mFastAlpha[i].mulDiv(slowSum, mSlowAlpha[i]);
            // Return log of M_normalized as z-space values
            // Transform will compute exp(z[i] - mean(z)) to get dominance
            // When HAS_IRRELEVANT_CLASS, write to indices 1..NUM_CLASSES-1 (index 0 = irrelevant, stays 0)
            uint256 outputIdx = HAS_IRRELEVANT_CLASS ? i + 1 : i;
            newZSpaceIndices[outputIdx] = mNorm.toInt256().lnWad();
        }

        return newZSpaceIndices;
    }
}
