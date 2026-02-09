// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import {IIndexEngine} from "../../interfaces/IIndexEngine.sol";
import {WAD} from "../../libraries/Constants.sol";
import {FixedPointMathLib} from "@solady/src/utils/FixedPointMathLib.sol";
import {SafeCastLib} from "@solady/src/utils/SafeCastLib.sol";

/// @title DGBM
/// @notice A Discrete GBM index engine with dynamic positive rate tracking.
contract DGBM is IIndexEngine {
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
    /// @notice Thrown when a measurement is outside [0,1]
    error InvalidMeasurement();

    /// @notice Lower clamp for inputs to expWad.
    int256 public constant EXP_UNDERFLOW = -20e18;
    /// @notice Upper clamp for inputs to expWad.
    int256 public constant EXP_OVERFLOW = 20e18;

    /// @notice The threshold determining whether a measurement is positive or negative. Scaled by 1e18.
    uint256 public immutable THRESHOLD;
    /// @notice The base volatility. Scaled by 1e18.
    uint256 public immutable SIGMA_BASE;
    /// @notice EMA decay factor. Scaled by 1e18 (cumulative when set to 1).
    uint256 public immutable DECAY;
    /// @notice The scaling factor for log returns. Scaled by 1e18.
    uint256 public immutable SCALING_FACTOR;

    /// @notice Weighted count of positive (up) measurements. Scaled by 1e18.
    uint256 public nUpWeighted;
    /// @notice Weighted count of negative (down) measurements. Scaled by 1e18.
    uint256 public nDownWeighted;

    /// @param threshold The threshold determining whether a measurement is positive or negative. Scaled by 1e18.
    /// @param sigmaBase Base log step size per update. Scaled by 1e18.
    /// @param initialPositiveRate The initial positive rate for EMA tracking. Must be in (0,1). Scaled by 1e18.
    /// @param decay The EMA decay factor. Scaled by 1e18 (cumulative when set to 1).
    /// @param scalingFactor A pure multiplier applied to log steps. Scaled by 1e18.
    constructor(
        uint256 threshold,
        uint256 sigmaBase,
        uint256 initialPositiveRate,
        uint256 decay,
        uint256 scalingFactor
    ) {
        if (threshold > WAD) revert InvalidThreshold();
        if (sigmaBase == 0) revert InvalidSigmaBase();
        if (initialPositiveRate == 0 || initialPositiveRate >= WAD) revert InvalidInitialPositiveRate();
        if (decay > WAD) revert InvalidDecay();
        if (scalingFactor == 0) revert InvalidScalingFactor();

        THRESHOLD = threshold;
        SIGMA_BASE = sigmaBase;
        DECAY = decay;
        SCALING_FACTOR = scalingFactor;

        // Initialize weighted counts from initialPositiveRate
        // N_up / (N_up + N_down) = initialPositiveRate
        nUpWeighted = initialPositiveRate;
        nDownWeighted = WAD - initialPositiveRate;
    }

    /// @inheritdoc IIndexEngine
    function nextIndex(uint256 index, uint256 measurement) external returns (uint256) {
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

        // Compute log return
        int256 logReturn;
        if (up) {
            // sigma_up = sigmaBase * (1 - positiveRate) / positiveRate
            uint256 sigmaUp = SIGMA_BASE.mulWad(WAD - positiveRate).divWad(positiveRate);
            logReturn = sigmaUp.toInt256();
        } else {
            // sigma_down = sigmaBase
            logReturn = -SIGMA_BASE.toInt256();
        }

        // Apply scaling factor
        logReturn = logReturn.sMulWad(SCALING_FACTOR.toInt256());

        // Clamp to prevent overflow in expWad
        logReturn = logReturn.clamp(EXP_UNDERFLOW, EXP_OVERFLOW);

        // nextIndex = index * exp(logReturn)
        return index.mulWad(logReturn.expWad().toUint256());
    }
}
