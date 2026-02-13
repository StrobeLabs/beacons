// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import {IGroupIndexEngine} from "../../interfaces/IGroupIndexEngine.sol";
import {EXP_OVERFLOW, EXP_UNDERFLOW, WAD} from "../../libraries/Constants.sol";
import {FixedPointMathLib} from "@solady/src/utils/FixedPointMathLib.sol";
import {SafeCastLib} from "@solady/src/utils/SafeCastLib.sol";

/// @title GeometricMeanDominance
/// @notice A Geometric Mean Dominance index engine
/// @dev Maintains dual EMAs per class. Outputs log-centered values ensuring product(indices) = 1.
contract GeometricMeanDominance is IGroupIndexEngine {
    using FixedPointMathLib for uint256;
    using FixedPointMathLib for int256;
    using SafeCastLib for uint256;
    using SafeCastLib for int256;

    /// @notice Thrown when classCount == 0
    error InvalidClassCount();
    /// @notice Thrown when decayFast > WAD
    error InvalidDecayFast();
    /// @notice Thrown when decaySlow > WAD
    error InvalidDecaySlow();
    /// @notice Thrown when alpha == 0
    error InvalidAlpha();
    /// @notice Thrown when outsideClass >= classCount (and not type(uint256).max)
    error InvalidOutsideClass();
    /// @notice Thrown when measurements length doesn't match classCount
    error InvalidMeasurementsLength();

    /// @notice Number of classes
    uint256 public immutable CLASS_COUNT;
    /// @notice Decay factor for fast EMA. Scaled by 1e18.
    uint256 public immutable DECAY_FAST;
    /// @notice Decay factor for slow EMA. Scaled by 1e18.
    uint256 public immutable DECAY_SLOW;
    /// @notice Smoothing constant for baseline calculation. Scaled by 1e18.
    uint256 public immutable ALPHA;
    /// @notice Index of outside/irrelevant class (type(uint256).max if none)
    uint256 public immutable OUTSIDE_CLASS;

    /// @notice Fast EMA values per class. Scaled by 1e18.
    uint256[] private _mFast;
    /// @notice Slow EMA values per class. Scaled by 1e18.
    uint256[] private _mSlow;

    /// @param numClasses Number of classes
    /// @param decayFast Decay factor for fast EMA. Scaled by 1e18.
    /// @param decaySlow Decay factor for slow EMA. Scaled by 1e18.
    /// @param alpha Smoothing constant for baseline calculation. Scaled by 1e18.
    /// @param outsideClass Index of outside/irrelevant class (type(uint256).max if none)
    constructor(uint256 numClasses, uint256 decayFast, uint256 decaySlow, uint256 alpha, uint256 outsideClass) {
        if (numClasses == 0) revert InvalidClassCount();
        if (decayFast > WAD) revert InvalidDecayFast();
        if (decaySlow > WAD) revert InvalidDecaySlow();
        if (alpha == 0) revert InvalidAlpha();
        if (outsideClass != type(uint256).max && outsideClass >= numClasses) revert InvalidOutsideClass();

        CLASS_COUNT = numClasses;
        DECAY_FAST = decayFast;
        DECAY_SLOW = decaySlow;
        ALPHA = alpha;
        OUTSIDE_CLASS = outsideClass;

        // Initialize EMAs uniformly
        _mFast = new uint256[](numClasses);
        _mSlow = new uint256[](numClasses);
        uint256 initial = WAD / numClasses;
        for (uint256 i = 0; i < numClasses; i++) {
            _mFast[i] = initial;
            _mSlow[i] = initial;
        }
    }

    /// @inheritdoc IGroupIndexEngine
    function nextIndices(uint256[] calldata measurements) external returns (uint256[] memory) {
        if (measurements.length != CLASS_COUNT) revert InvalidMeasurementsLength();

        // Apply evidence weighting if OUTSIDE_CLASS is set
        uint256[] memory x = new uint256[](CLASS_COUNT);
        if (OUTSIDE_CLASS != type(uint256).max) {
            // Weight evidence by (1 - outside_prob)
            uint256 evidenceWeight = WAD - measurements[OUTSIDE_CLASS];
            for (uint256 i = 0; i < CLASS_COUNT; i++) {
                if (i != OUTSIDE_CLASS) x[i] = measurements[i].mulWad(evidenceWeight);
            }
        } else {
            for (uint256 i = 0; i < CLASS_COUNT; i++) {
                x[i] = measurements[i];
            }
        }

        // Update EMAs: m = decay * m + x
        for (uint256 i = 0; i < CLASS_COUNT; i++) {
            _mFast[i] = DECAY_FAST.mulWad(_mFast[i]) + x[i];
            _mSlow[i] = DECAY_SLOW.mulWad(_mSlow[i]) + x[i];
        }

        return _computeIndices();
    }

    /// @inheritdoc IGroupIndexEngine
    function indices() external view returns (uint256[] memory) {
        return _computeIndices();
    }

    /// @inheritdoc IGroupIndexEngine
    function classCount() external view returns (uint256) {
        return CLASS_COUNT;
    }

    /// @notice Returns the current fast EMA values
    /// @return mFastValues Array of fast EMA values per class
    function mFast() external view returns (uint256[] memory) {
        return _mFast;
    }

    /// @notice Returns the current slow EMA values
    /// @return mSlowValues Array of slow EMA values per class
    function mSlow() external view returns (uint256[] memory) {
        return _mSlow;
    }

    /// @dev Computes indices using log-centering for product = 1 invariant
    function _computeIndices() internal view returns (uint256[] memory result) {
        result = new uint256[](CLASS_COUNT);

        // Calculate dynamic baseline: p[i] = (mSlow[i] + alpha) / sum(mSlow + alpha)
        uint256 slowSum = 0;
        for (uint256 i = 0; i < CLASS_COUNT; i++) {
            slowSum += _mSlow[i] + ALPHA;
        }

        // Calculate log ratios and their mean
        int256[] memory logRatios = new int256[](CLASS_COUNT);
        int256 logSum = 0;

        for (uint256 i = 0; i < CLASS_COUNT; i++) {
            // p[i] = (mSlow[i] + alpha) / slowSum
            uint256 p = (_mSlow[i] + ALPHA).divWad(slowSum);

            // ratio = (mFast[i] + alpha) / p[i]
            uint256 ratio = (_mFast[i] + ALPHA).divWad(p);

            // log(ratio), clamped for safety
            int256 logRatio;
            if (ratio == 0) logRatio = EXP_UNDERFLOW; // Very negative
            else logRatio = ratio.toInt256().lnWad();
            logRatios[i] = logRatio;
            logSum += logRatio;
        }

        // Mean of log ratios
        int256 logMean = logSum / int256(CLASS_COUNT);

        // Centered values: centered[i] = log(ratio[i]) - mean(log(ratios))
        // Index = exp(centered[i])
        // This ensures product(indices) = exp(sum(centered)) = exp(0) = 1
        uint256 indexSum = 0;
        for (uint256 i = 0; i < CLASS_COUNT; i++) {
            int256 centered = logRatios[i] - logMean;

            // Clamp for expWad safety
            if (centered < EXP_UNDERFLOW) centered = EXP_UNDERFLOW;
            else if (centered > EXP_OVERFLOW) centered = EXP_OVERFLOW;

            result[i] = centered.expWad().toUint256();
            indexSum += result[i];
        }

        // Normalize to ensure sum is reasonable (product = 1 is the invariant, not sum = 1)
        // But we still want indices to be in a reasonable range
        // Note: For geometric mean invariant, we don't normalize by sum
        // The indices should satisfy: product(indices) ≈ WAD^n / WAD^n = 1
        // Actually, let's ensure the geometric mean equals WAD
        // For that, each index should be scaled so that product = WAD^n

        return result;
    }
}
