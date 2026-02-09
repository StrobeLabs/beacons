// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import {IIndexEngine} from "../../interfaces/IIndexEngine.sol";
import {WAD, WAD_EPSILON, WAD_MINUS_EPSILON} from "../../libraries/Constants.sol";
import {FixedPointMathLib} from "@solady/src/utils/FixedPointMathLib.sol";
import {SafeCastLib} from "@solady/src/utils/SafeCastLib.sol";

/// @title LBDGBM
/// @notice A Logit-Bounded Discrete GBM index engine with dynamic positive rate tracking.
contract LBDGBM is IIndexEngine {
    using FixedPointMathLib for *;
    using SafeCastLib for *;

    /// @notice Thrown when the threshold is outside [0,1]
    error InvalidThreshold();
    /// @notice Thrown when the sigmaBase == 0
    error InvalidSigmaBase();
    /// @notice Thrown when the initialPositiveRate is outside (0,1)
    error InvalidInitialPositiveRate();
    /// @notice Thrown when the decay > 1
    error InvalidDecay();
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

    /// @notice Lower clamp for inputs to expWad.
    int256 public constant EXP_UNDERFLOW = -20e18;
    /// @notice Upper clamp for inputs to expWad.
    int256 public constant EXP_OVERFLOW = 20e18;

    /// @notice Threshold determining whether a measurement is positive or negative. Scaled by 1e18.
    uint256 public immutable THRESHOLD;
    /// @notice The base volatility. Scaled by 1e18.
    uint256 public immutable SIGMA_BASE;
    /// @notice EMA decay factor. Scaled by 1e18 (cumulative when set to 1).
    uint256 public immutable DECAY;
    /// @notice The scaling factor for z steps. Scaled by 1e18.
    uint256 public immutable SCALING_FACTOR;
    /// @notice Steepness of the sigmoid function used to convert between z and index values. Scaled by 1e18.
    int256 public immutable STEEPNESS;
    /// @notice Lower bound of the index value.
    uint256 public immutable LOWER;
    /// @notice Difference between upper and lower bound of the index value (UPPER - LOWER).
    uint256 public immutable BOUND_RANGE;

    /// @notice Weighted count of positive (up) measurements. Scaled by 1e18.
    uint256 public nUpWeighted;
    /// @notice Weighted count of negative (down) measurements. Scaled by 1e18.
    uint256 public nDownWeighted;

    /// @notice Internal latent state which is converted to an index value.
    int256 private _z;

    /// @param threshold The threshold determining whether a measurement is positive or negative. Scaled by 1e18.
    /// @param sigmaBase Base z step size per update. Scaled by 1e18.
    /// @param initialPositiveRate The initial positive rate for EMA tracking. Must be in (0,1). Scaled by 1e18.
    /// @param decay The EMA decay factor. Scaled by 1e18 (cumulative when set to 1).
    /// @param scalingFactor A pure multiplier applied to z steps. Scaled by 1e18.
    /// @param steepness The steepness of the sigmoid function used to convert between z & index values. Scaled by 1e18.
    /// @param lower The lower bound of the index value.
    /// @param upper The upper bound of the index value.
    /// @param initialIndex The initial index value.
    constructor(
        uint256 threshold,
        uint256 sigmaBase,
        uint256 initialPositiveRate,
        uint256 decay,
        uint256 scalingFactor,
        uint256 steepness,
        uint256 lower,
        uint256 upper,
        uint256 initialIndex
    ) {
        if (threshold > WAD) revert InvalidThreshold();
        if (sigmaBase == 0) revert InvalidSigmaBase();
        if (initialPositiveRate == 0 || initialPositiveRate >= WAD) revert InvalidInitialPositiveRate();
        if (decay > WAD) revert InvalidDecay();
        if (scalingFactor == 0) revert InvalidScalingFactor();
        if (steepness == 0) revert InvalidSteepness();
        if (lower >= upper) revert InvalidBounds();
        if (initialIndex < lower || initialIndex > upper) revert InvalidInitialIndex();

        THRESHOLD = threshold;
        SIGMA_BASE = sigmaBase;
        DECAY = decay;
        SCALING_FACTOR = scalingFactor;
        STEEPNESS = steepness.toInt256();
        LOWER = lower;
        BOUND_RANGE = upper - lower;

        _z = indexToZ(initialIndex);

        // Initialize weighted counts from initialPositiveRate
        nUpWeighted = initialPositiveRate;
        nDownWeighted = WAD - initialPositiveRate;
    }

    /// @inheritdoc IIndexEngine
    function nextIndex(uint256, uint256 measurement) external returns (uint256) {
        if (measurement > WAD) revert InvalidMeasurement();

        bool up = measurement > THRESHOLD;

        // Apply decay to weighted counts
        nUpWeighted = DECAY.mulWad(nUpWeighted);
        nDownWeighted = DECAY.mulWad(nDownWeighted);

        // Add measurement indicator (1 if up, 0 if down)
        if (up) nUpWeighted += WAD;
        else nDownWeighted += WAD;

        // Compute positive rate = N_up / (N_up + N_down)
        uint256 positiveRate = nUpWeighted.divWad(nUpWeighted + nDownWeighted);

        // Compute z step
        int256 zStep;
        if (up) {
            // sigma_up = sigmaBase * (1 - positiveRate) / positiveRate
            uint256 sigmaUp = SIGMA_BASE.mulWad(WAD - positiveRate).divWad(positiveRate);
            zStep = sigmaUp.toInt256();
        } else {
            // sigma_down = sigmaBase
            zStep = -SIGMA_BASE.toInt256();
        }

        // z = z + zStep * scalingFactor
        _z += zStep.sMulWad(SCALING_FACTOR.toInt256());

        return zToIndex(_z);
    }

    /// @dev Converts an index value to the internal z value.
    /// @param index The index value.
    /// @return z The internal z value.
    function indexToZ(uint256 index) internal view returns (int256) {
        // p = (index - lower) / (upper - lower)
        uint256 p = (index - LOWER).divWad(BOUND_RANGE);
        p = p.clamp(WAD_EPSILON, WAD_MINUS_EPSILON); // clamp p to keep lnWad safe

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
