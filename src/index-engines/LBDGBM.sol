// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import {IIndexEngine} from "../interfaces/IIndexEngine.sol";
import {UINT_Q96, WAD, WEI} from "../libraries/Constants.sol";
import {FixedPointMathLib} from "solady/utils/FixedPointMathLib.sol";
import {SafeCastLib} from "solady/utils/SafeCastLib.sol";

/// @title LBDGBM
/// @notice A Logit-Bounded Discrete GBM index engine.
contract LBDGBM is IIndexEngine {
    using FixedPointMathLib for *;
    using SafeCastLib for *;

    /// @notice Thrown when the threshold is outside [0,1]
    error InvalidThreshold();
    /// @notice Thrown when the sigmaBase == 0
    error InvalidSigmaBase();
    /// @notice Thrown when the positiveRate is outside [0,1)
    error InvalidPositiveRate();
    /// @notice Thrown when the scalingFactor == 0
    error InvalidScalingFactor();
    /// @notice Thrown when the steepness == 0
    error InvalidSteepness();
    /// @notice Thrown when the lower bound is greater than or equal to the upper bound
    error InvalidBounds();
    /// @notice Thrown when the initial index is outside the bounds
    error InvalidInitialIndex();
    /// @notice Thrown when a measurement is outside [0,1]
    error InvalidMeasurement();

    /// @notice Difference between WAD and WEI (1e18 - 1). Helps clamp values in [0,1] away from 1 to keep lnWad safe.
    uint256 public constant WAD_MINUS_WEI = WAD - WEI;

    /// @notice Lower clamp for inputs to expWad.
    int256 public constant EXP_UNDERFLOW = -45e18;
    /// @notice Upper clamp for inputs to expWad.
    int256 public constant EXP_OVERFLOW = 45e18;

    /// @notice Threshold determining whether a measurement is positive or negative. Scaled by 2^96.
    uint256 public immutable THRESHOLD;
    /// @notice Steepness of the sigmoid function used to convert between z and index values. Scaled by 1e18.
    int256 public immutable STEEPNESS;
    /// @notice Lower bound of the index value.
    uint256 public immutable LOWER;
    /// @notice Difference between upper and lower bound of the index value (UPPER - LOWER).
    uint256 public immutable BOUND_RANGE;

    /// @notice Amount z is incremented by for positive measurements. Scaled by 1e18.
    int256 public immutable STEP_UP;
    /// @notice Amount z is decremented by for negative measurements. Scaled by 1e18.
    int256 public immutable STEP_DOWN;

    /// @notice Internal latent state which is converted to an index value.
    int256 private _z;

    /// @param threshold The threshold determining whether a measurement is positive or negative. Scaled by 2^96.
    /// @param sigmaBase Base z step size per update. Scaled by 1e18.
    /// @param positiveRate The assumed probability of a positive measurement. Used to rebalance up/down step sizes so
    /// the expected step is ~0 when the observed positive rate matches this value. Scaled by 1e18.
    /// @param scalingFactor A pure multiplier applied to steps. Does not impact class imbalance. Scaled by 1e18.
    /// @param steepness The steepness of the sigmoid function used to convert between z & index values. Scaled by 1e18.
    /// @param lower The lower bound of the index value.
    /// @param upper The upper bound of the index value.
    /// @param initialIndex The initial index value.
    constructor(
        uint256 threshold,
        uint256 sigmaBase,
        uint256 positiveRate,
        uint256 scalingFactor,
        uint256 steepness,
        uint256 lower,
        uint256 upper,
        uint256 initialIndex
    ) {
        if (threshold > UINT_Q96) revert InvalidThreshold();
        if (sigmaBase == 0) revert InvalidSigmaBase();
        if (positiveRate == 0 || positiveRate >= WAD) revert InvalidPositiveRate();
        if (scalingFactor == 0) revert InvalidScalingFactor();
        if (steepness == 0) revert InvalidSteepness();
        if (lower >= upper) revert InvalidBounds();
        if (initialIndex < lower || initialIndex > upper) revert InvalidInitialIndex();

        THRESHOLD = threshold;
        STEEPNESS = steepness.toInt256();
        LOWER = lower;
        BOUND_RANGE = upper - lower;

        _z = indexToZ(initialIndex);

        // scaledSigmaBase = sigmaBase * scalingFactor
        uint256 scaledSigmaBase = sigmaBase.mulWad(scalingFactor);

        // STEP_UP = scaledSigmaBase * (1 - positiveRate) / positiveRate
        STEP_UP = scaledSigmaBase.fullMulDiv(WAD - positiveRate, positiveRate).toInt256();
        // STEP_DOWN = -scaledSigmaBase
        STEP_DOWN = -scaledSigmaBase.toInt256();
    }

    /// @inheritdoc IIndexEngine
    function nextIndex(
        uint256,
        /*index*/
        uint256 measurement
    )
        external
        returns (uint256)
    {
        if (measurement > UINT_Q96) revert InvalidMeasurement();

        _z += measurement > THRESHOLD ? STEP_UP : STEP_DOWN;
        return zToIndex(_z);
    }

    /// @dev Converts an index value to the internal z value.
    /// @param index The index value.
    /// @return z The internal z value.
    function indexToZ(uint256 index) internal view returns (int256) {
        // p = (index - lower) / (upper - lower)
        uint256 p = (index - LOWER).divWad(BOUND_RANGE);
        p = p.clamp(WEI, WAD_MINUS_WEI); // clamp p to keep lnWad safe

        // logit = ln[p / (1 - p)]
        int256 logit = p.divWad(WAD - p).toInt256().lnWad();
        // z = logit / steepness
        return logit.sDivWad(STEEPNESS);
    }

    /// @dev Converts the internal z value to an index value.
    /// @param z The internal z value.
    /// @return index The index value.
    function zToIndex(int256 z) internal view returns (uint256) {
        // x = z * steepness
        int256 x = z.sMulWad(STEEPNESS);
        x = x.clamp(EXP_UNDERFLOW, EXP_OVERFLOW); // clamp x to keep expWad safe

        // s = sigmoid(x) = 1 / (1 + e^(-x))
        uint256 s = WAD.divWad(WAD + (-x).expWad().toUint256());
        // index = lower + (upper - lower) * s
        return LOWER + BOUND_RANGE.mulWad(s);
    }
}
