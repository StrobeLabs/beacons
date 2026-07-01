// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import {IBaseFn} from "../../../interfaces/IBaseFn.sol";
import {EXP_OVERFLOW, HALF_WAD, WAD} from "../../../libraries/Constants.sol";
import {CallerBound} from "../../base/CallerBound.sol";
import {FixedPointMathLib} from "solady/utils/FixedPointMathLib.sol";
import {SafeCastLib} from "solady/utils/SafeCastLib.sol";

/// @title CGBM
/// @notice A base function that transforms a binary prediction into a log return.
contract CGBM is CallerBound, IBaseFn {
    using FixedPointMathLib for *;
    using SafeCastLib for *;

    /// @notice Thrown when sigmaBase == 0.
    error InvalidSigmaBase();
    /// @notice Thrown when scalingFactor == 0.
    error InvalidScalingFactor();
    /// @notice Thrown when decay == 0 || decay > 1.
    error InvalidDecay();
    /// @notice Thrown when alpha == 0. A zero exponent makes every non-neutral prediction a magnitude-one
    ///         signal (binary-sign behavior); DGBM is the explicit binary-mode base function.
    error InvalidAlpha();
    /// @notice Thrown when initialSigmaRatio == 0 or its squared variance prior (fSqDown) rounds to zero.
    error InvalidInitialSigmaRatio();
    /// @notice Thrown when minVariance is zero, so large that the floored sigma rounds to zero (a frozen
    ///         beacon), or so small that the floored sigma exceeds the safe per-report latent delta.
    error InvalidMinVariance();
    /// @notice Thrown when the derived SCALED_SIGMA_BASE rounds to zero (dust sigmaBase * scalingFactor).
    error InvalidScaledSigmaBase();

    /// @notice The base volatility. Scaled by WAD.
    uint256 public immutable SCALED_SIGMA_BASE;
    /// @notice Power law exponent. Scaled by WAD.
    int256 public immutable ALPHA;
    /// @notice EMA decay factor. Scaled by WAD (cumulative when set to 1).
    uint256 public immutable DECAY;
    /// @notice Lower bound on the variance factor; floors sigma so a one-sided or all-neutral run of
    ///         predictions cannot drive the variance to zero and revert. Scaled by WAD.
    uint256 public immutable MIN_VARIANCE;

    /// @notice Decay-adjusted sum of positive magnitudes. Scaled by WAD.
    uint256 public mUp;
    /// @notice Decay-adjusted sum of negative magnitudes. Scaled by WAD.
    uint256 public mDown;
    /// @notice Decay-adjusted sum of squared positive magnitudes. Scaled by WAD.
    uint256 public fSqUp;
    /// @notice Decay-adjusted sum of squared negative magnitudes. Scaled by WAD.
    uint256 public fSqDown;
    /// @notice Decay-adjusted sample size for variance calculation. Scaled by WAD.
    uint256 public effectiveN;

    /// @dev All scalar parameters are scaled by WAD. `binder` is the only address allowed to call bind().
    constructor(
        uint256 sigmaBase,
        uint256 scalingFactor,
        uint256 alpha,
        uint256 decay,
        uint256 initialSigmaRatio,
        uint256 minVariance,
        address binder
    ) CallerBound(binder) {
        if (sigmaBase == 0) revert InvalidSigmaBase();
        if (scalingFactor == 0) revert InvalidScalingFactor();
        if (alpha == 0) revert InvalidAlpha();
        // decay == 0 clears prior state on every update
        if (decay == 0 || decay > WAD) revert InvalidDecay();
        if (initialSigmaRatio == 0) revert InvalidInitialSigmaRatio();
        if (minVariance == 0) revert InvalidMinVariance();

        SCALED_SIGMA_BASE = sigmaBase.mulWad(scalingFactor);
        // reject derived dust: a zero scaled base sigma can never produce a nonzero return
        if (SCALED_SIGMA_BASE == 0) revert InvalidScaledSigmaBase();

        // Sigma at the variance floor is the LARGEST sigma any report can use (varianceFactor is floored at
        // minVariance). Reject configs where that ceiling is degenerate: a floored sigma of zero freezes
        // every report, and a floored sigma above the transform-safe z domain lets a single report's latent
        // delta traverse the entire supported exponentiation range. Deeper transform/price-domain validation
        // belongs in deployment tooling.
        uint256 sigmaAtFloor = SCALED_SIGMA_BASE.divWad(minVariance.sqrtWad());
        if (sigmaAtFloor == 0 || sigmaAtFloor > uint256(EXP_OVERFLOW)) revert InvalidMinVariance();

        ALPHA = alpha.toInt256();
        DECAY = decay;
        MIN_VARIANCE = minVariance;

        mUp = WAD;
        mDown = initialSigmaRatio;
        fSqUp = WAD;
        fSqDown = initialSigmaRatio.mulWad(initialSigmaRatio);
        // reject a dust initialSigmaRatio whose squared variance prior rounds to zero
        if (fSqDown == 0) revert InvalidInitialSigmaRatio();
        effectiveN = WAD;
    }

    /// @inheritdoc IBaseFn
    function zDelta(uint256 prediction) external returns (int256) {
        _checkAuthorizedCaller();

        if (prediction > WAD) revert InvalidPrediction();
        // when prediction equals 0.5, treated as negative
        bool pos = prediction > HALF_WAD;

        // normalize prediction from [0, 1] -> [-1, 1], then take absolute value (|2 * prediction - 1|)
        uint256 normP = pos ? (2 * prediction - WAD) : (WAD - 2 * prediction);
        // magnitude = normP^α. normP == 0 at the neutral prediction (HALF_WAD); 0^ALPHA == 0, but
        // powWad(0) reverts via ln(0), so handle it explicitly as a zero-magnitude (no-signal) sample.
        uint256 m = normP == 0 ? 0 : normP.toInt256().powWad(ALPHA).toUint256();

        // decay mUp and mDown, then add magnitude to the appropriate sum
        mUp = DECAY.mulWad(mUp);
        mDown = DECAY.mulWad(mDown);
        pos ? mUp += m : mDown += m;

        // pHat = mUp / (mUp + mDown), oneMinusPHat = mDown / (mUp + mDown)
        uint256 mTotal = mUp + mDown;
        uint256 pHat = mUp.divWad(mTotal);
        uint256 oneMinusPHat = mDown.divWad(mTotal);

        // variance scaling: normalize sigma so realized variance is approximately constant
        uint256 mSq = m.mulWad(m);

        // decay fSqUp and fSqDown, then add magnitude^2 to the appropriate sum
        fSqUp = DECAY.mulWad(fSqUp);
        fSqDown = DECAY.mulWad(fSqDown);
        pos ? fSqUp += mSq : fSqDown += mSq;

        // decay effectiveN, then add 1
        effectiveN = DECAY.mulWad(effectiveN) + WAD;

        // varianceFactor = ((1 - pHat)^2 * fSqUp + pHat^2 * fSqDown) / effectiveN
        uint256 varianceFactor =
            (oneMinusPHat.mulWad(oneMinusPHat).mulWad(fSqUp) + pHat.mulWad(pHat).mulWad(fSqDown)).divWad(effectiveN);

        // floor the variance so a one-sided or all-neutral run cannot round it to zero and revert divWad below
        if (varianceFactor < MIN_VARIANCE) varianceFactor = MIN_VARIANCE;

        // sigma = sigmaBase * scalingFactor / sqrt(varianceFactor)
        uint256 sqrtVariance = varianceFactor.sqrtWad();
        uint256 sigma = SCALED_SIGMA_BASE.divWad(sqrtVariance);

        // symmetric return formula: linear in pHat, eliminates Jensen drift
        // positive: magnitude * sigma * (1 - pHat)
        // negative: -magnitude * sigma * pHat
        uint256 mSigma = m.mulWad(sigma);
        return pos ? mSigma.mulWad(oneMinusPHat).toInt256() : -mSigma.mulWad(pHat).toInt256();
    }
}
