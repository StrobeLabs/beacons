// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import {IIndexEngine} from "../../interfaces/IIndexEngine.sol";
import {HALF_WAD, INT_WAD, WAD} from "../../libraries/Constants.sol";
import {FixedPointMathLib} from "@solady/src/utils/FixedPointMathLib.sol";
import {SafeCastLib} from "@solady/src/utils/SafeCastLib.sol";

/// @title CGBM
/// @notice A Continuous GBM index engine with configurable alpha and variance scaling.
contract CGBM is IIndexEngine {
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
    /// @notice Thrown when the measurement is outside [0,1].
    error InvalidMeasurement();

    /// @notice Lower clamp for inputs to expWad.
    int256 public constant EXP_UNDERFLOW = -20e18;
    /// @notice Upper clamp for inputs to expWad.
    int256 public constant EXP_OVERFLOW = 20e18;

    /// @notice The base volatility. Scaled by 1e18.
    uint256 public immutable SIGMA_BASE;
    /// @notice Power law exponent. Scaled by 1e18.
    int256 public immutable ALPHA;
    /// @notice Initial sigma ratio (M_down/M_up). Scaled by 1e18.
    uint256 public immutable INITIAL_SIGMA_RATIO;
    /// @notice Whether to apply variance scaling to normalize total volatility.
    bool public immutable VARIANCE_SCALING;
    /// @notice EMA decay factor. Scaled by 1e18 (cumulative when set to 1).
    uint256 public immutable DECAY;
    /// @notice The scaling factor for log returns. Scaled by 1e18.
    uint256 public immutable SCALING_FACTOR;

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

    /// @param sigmaBase The base volatility. Scaled by 1e18.
    /// @param alpha The power law exponent. Scaled by 1e18.
    /// @param initialSigmaRatio The initial sigma ratio (M_down/M_up). Scaled by 1e18.
    /// @param varianceScaling Whether to apply variance scaling to normalize total volatility.
    /// @param decay The EMA decay factor. Scaled by 1e18 (cumulative when set to 1).
    /// @param scalingFactor The scaling factor for log returns. Scaled by 1e18.
    constructor(
        uint256 sigmaBase,
        uint256 alpha,
        uint256 initialSigmaRatio,
        bool varianceScaling,
        uint256 decay,
        uint256 scalingFactor
    ) {
        if (sigmaBase == 0) revert InvalidSigmaBase();
        if (initialSigmaRatio == 0) revert InvalidInitialSigmaRatio();
        if (decay > WAD) revert InvalidDecay();
        if (scalingFactor == 0) revert InvalidScalingFactor();

        SIGMA_BASE = sigmaBase;
        ALPHA = alpha.toInt256();
        INITIAL_SIGMA_RATIO = initialSigmaRatio;
        VARIANCE_SCALING = varianceScaling;
        DECAY = decay;
        SCALING_FACTOR = scalingFactor;

        // Initialize state following LBCGBM pattern
        mUpWeighted = WAD;
        mDownWeighted = initialSigmaRatio;
        fSqUpWeighted = WAD;
        fSqDownWeighted = initialSigmaRatio.mulWad(initialSigmaRatio);
        effectiveN = WAD;
    }

    /// @inheritdoc IIndexEngine
    function nextIndex(uint256 index, uint256 measurement) external returns (uint256) {
        if (measurement > WAD) revert InvalidMeasurement();
        bool up = measurement > HALF_WAD;

        // Normalize measurement from [0, 1] -> [-1, 1], then take absolute value (|2 * measurement - 1|)
        uint256 xNorm = (2 * measurement.toInt256() - INT_WAD).abs();

        // magnitude = xNorm^α (using powWad for flexible exponent)
        uint256 magnitude = xNorm.toInt256().powWad(ALPHA).toUint256();
        // magnitude^2 for variance tracking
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

        // sigmaRatio = mDownWeighted / mUpWeighted (no conditional - initialization handles edge case)
        uint256 sigmaRatio = mDownWeighted.divWad(mUpWeighted);

        // Compute sigma (adjusted for variance if enabled)
        uint256 sigma;
        if (VARIANCE_SCALING) {
            // Update effective sample size: effectiveN = decay * effectiveN + 1
            effectiveN = DECAY.mulWad(effectiveN) + WAD;

            // varianceFactor = (sigmaRatio^2 * fSqUp + fSqDown) / effectiveN
            uint256 sigmaRatioSq = sigmaRatio.mulWad(sigmaRatio);
            uint256 varianceFactor = (sigmaRatioSq.mulWad(fSqUpWeighted) + fSqDownWeighted).divWad(effectiveN);

            // sigma = sigmaBase / sqrt(varianceFactor)
            uint256 sqrtVariance = varianceFactor.sqrtWad();
            sigma = SIGMA_BASE.divWad(sqrtVariance);
        } else {
            sigma = SIGMA_BASE;
        }

        // Compute log return
        int256 logReturn;
        if (up) {
            // sigmaUp = sigma * sigmaRatio
            uint256 sigmaUp = sigma.mulWad(sigmaRatio);
            // logReturn = magnitude * sigmaUp
            logReturn = magnitude.mulWad(sigmaUp).toInt256();
        } else {
            // logReturn = -magnitude * sigma
            logReturn = -magnitude.mulWad(sigma).toInt256();
        }

        // Apply scaling factor
        logReturn = logReturn.sMulWad(SCALING_FACTOR.toInt256());

        // Clamp to prevent overflow in expWad
        logReturn = logReturn.clamp(EXP_UNDERFLOW, EXP_OVERFLOW);

        // index * e^logReturn
        return index.mulWad(logReturn.expWad().toUint256());
    }
}
