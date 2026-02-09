// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import {IIndexEngine} from "../../interfaces/IIndexEngine.sol";
import {HALF_WAD, INT_HALF_WAD, WAD, WEI} from "../../libraries/Constants.sol";
import {FixedPointMathLib} from "@solady/src/utils/FixedPointMathLib.sol";
import {SafeCastLib} from "@solady/src/utils/SafeCastLib.sol";

/// @title LBCGBM
/// @notice A Logit-Bounded Continuous GBM index engine.
contract LBCGBM is IIndexEngine {
    using FixedPointMathLib for *;
    using SafeCastLib for *;

    /// @notice Thrown when sigmaBase == 0.
    error InvalidSigmaBase();
    /// @notice Thrown when initialSigmaRatio == 0.
    error InvalidInitialSigmaRatio();
    /// @notice Thrown when decay > 1.
    error InvalidDecay();
    /// @notice Thrown when scalingFactor == 0.
    error InvalidScalingFactor();
    /// @notice Thrown when steepness == 0.
    error InvalidSteepness();
    /// @notice Thrown when lower >= upper.
    error InvalidBounds();
    /// @notice Thrown when initialIndex is outside bounds.
    error InvalidInitialIndex();
    /// @notice Thrown when measurement is outside [0,1].
    error InvalidMeasurement();

    /// @notice Difference between WAD and WEI (1e18 - 1). Helps clamp values in [0,1] away from 1 to keep lnWad safe.
    uint256 public constant WAD_MINUS_WEI = WAD - WEI;

    /// @notice Lower clamp for inputs to expWad.
    int256 public constant EXP_UNDERFLOW = -45e18;
    /// @notice Upper clamp for inputs to expWad.
    int256 public constant EXP_OVERFLOW = 45e18;

    /// @notice The base volatility. Scaled by 1e18.
    uint256 public immutable SIGMA_BASE;
    /// @notice Power law exponent. False for linear (|z|^1), true for quadratic (|z|^2).
    bool public immutable QUADRATIC_POWER_LAW;
    /// @notice Initial sigma ratio (M_down/M_up). Scaled by 1e18.
    uint256 public immutable INITIAL_SIGMA_RATIO;
    /// @notice Whether to apply variance scaling to normalize total volatility.
    bool public immutable VARIANCE_SCALING;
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

    /// @notice Weighted sum of up magnitudes. Scaled by 1e18.
    uint256 public mUpWeighted;
    /// @notice Weighted sum of down magnitudes. Scaled by 1e18.
    uint256 public mDownWeighted;
    /// @notice Weighted sum of squared up magnitudes. Scaled by 1e18.
    uint256 public fSqUpWeighted;
    /// @notice Weighted sum of squared down magnitudes. Scaled by 1e18.
    uint256 public fSqDownWeighted;
    /// @notice Effective sample size for variance calculation. Scaled by 1e18.
    uint256 public effectiveN;

    /// @notice Internal latent state which is converted to an index value.
    int256 private _z;

    /// @param sigmaBase The base volatility. Scaled by 1e18.
    /// @param quadraticPowerLaw Whether to use a quadratic or linear power law.
    /// @param initialSigmaRatio The initial sigma ratio (M_down/M_up). Scaled by 1e18.
    /// @param varianceScaling Whether to apply variance scaling to normalize total volatility.
    /// @param decay The EMA decay factor. Scaled by 1e18 (cumulative when set to 1).
    /// @param scalingFactor The scaling factor for z steps. Scaled by 1e18.
    /// @param steepness The steepness of the sigmoid function used to convert between z & index values. Scaled by 1e18.
    /// @param lower The lower bound of the index value.
    /// @param upper The upper bound of the index value.
    /// @param initialIndex The initial index value.
    constructor(
        uint256 sigmaBase,
        bool quadraticPowerLaw,
        uint256 initialSigmaRatio,
        bool varianceScaling,
        uint256 decay,
        uint256 scalingFactor,
        uint256 steepness,
        uint256 lower,
        uint256 upper,
        uint256 initialIndex
    ) {
        if (sigmaBase == 0) revert InvalidSigmaBase();
        if (initialSigmaRatio == 0) revert InvalidInitialSigmaRatio();
        if (decay > WAD) revert InvalidDecay();
        if (scalingFactor == 0) revert InvalidScalingFactor();
        if (steepness == 0) revert InvalidSteepness();
        if (lower >= upper) revert InvalidBounds();
        if (initialIndex < lower || initialIndex > upper) revert InvalidInitialIndex();

        SIGMA_BASE = sigmaBase;
        QUADRATIC_POWER_LAW = quadraticPowerLaw;
        INITIAL_SIGMA_RATIO = initialSigmaRatio;
        VARIANCE_SCALING = varianceScaling;
        DECAY = decay;
        SCALING_FACTOR = scalingFactor;
        STEEPNESS = steepness.toInt256();
        LOWER = lower;
        BOUND_RANGE = upper - lower;

        mUpWeighted = WAD;
        mDownWeighted = initialSigmaRatio;
        fSqUpWeighted = WAD;
        fSqDownWeighted = initialSigmaRatio.mulWad(initialSigmaRatio);
        effectiveN = WAD;

        _z = indexToZ(initialIndex);
    }

    /// @inheritdoc IIndexEngine
    function nextIndex(uint256, uint256 measurement) external returns (uint256) {
        if (measurement > WAD) revert InvalidMeasurement();
        bool up = measurement > HALF_WAD;

        // Update effective sample size: effectiveN = decay * effectiveN + 1
        effectiveN = DECAY.mulWad(effectiveN) + WAD;

        // Normalize measurement from [0, 1] -> [-1, 1], then take absolute value (|z| = 2 * |measurement - 0.5|)
        uint256 absZ = 2 * (measurement.toInt256() - INT_HALF_WAD).abs();

        // magnitude = |z|^α = |z|^2 if quadratic; = |z|^1 = |z| if linear
        uint256 magnitude = QUADRATIC_POWER_LAW ? absZ.mulWad(absZ) : absZ;
        uint256 magnitudeSq = magnitude.mulWad(magnitude);

        // Apply decay to weighted sums
        mUpWeighted = DECAY.mulWad(mUpWeighted);
        mDownWeighted = DECAY.mulWad(mDownWeighted);
        fSqUpWeighted = DECAY.mulWad(fSqUpWeighted);
        fSqDownWeighted = DECAY.mulWad(fSqDownWeighted);

        // Add magnitude to the side that the measurement was classified to (neutral treated as down)
        if (up) {
            mUpWeighted += magnitude;
            fSqUpWeighted += magnitudeSq;
        } else {
            mDownWeighted += magnitude;
            fSqDownWeighted += magnitudeSq;
        }

        // sigmaRatio = mDownWeighted / mUpWeighted
        uint256 sigmaRatio = mDownWeighted.divWad(mUpWeighted);

        // Compute sigma (adjusted for variance if enabled)
        uint256 sigma;
        if (VARIANCE_SCALING) {
            // varianceFactor = (sigmaRatio² * fSqUp + fSqDown) / effectiveN
            uint256 sigmaRatioSq = sigmaRatio.mulWad(sigmaRatio);
            uint256 varianceFactor = (sigmaRatioSq.mulWad(fSqUpWeighted) + fSqDownWeighted).divWad(effectiveN);
            // sigmaAdjusted = sigmaBase / sqrt(varianceFactor)
            // sqrt of WAD-scaled value gives 1e9-scaled result, so multiply by 1e9 to get WAD
            uint256 sqrtVariance = varianceFactor.sqrt() * 1e9;
            sigma = SIGMA_BASE.divWad(sqrtVariance);
        } else {
            sigma = SIGMA_BASE;
        }

        // Compute z step
        int256 zStep;
        if (up) {
            // sigmaUp = sigma * sigmaRatio
            uint256 sigmaUp = sigma.mulWad(sigmaRatio);
            // zStep = magnitude * sigmaUp
            zStep = magnitude.mulWad(sigmaUp).toInt256();
        } else {
            // zStep = -magnitude * sigma
            zStep = -magnitude.mulWad(sigma).toInt256();
        }

        // Apply scaling factor and update z
        _z += zStep.sMulWad(SCALING_FACTOR.toInt256());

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
