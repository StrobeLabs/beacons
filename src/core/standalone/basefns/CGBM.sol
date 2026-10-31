// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { FixedPointMathLib } from "solady/src/utils/FixedPointMathLib.sol";
import { SafeCastLib } from "solady/src/utils/SafeCastLib.sol";

import { IBaseFn } from "../../../interfaces/IBaseFn.sol";

import { EXP_OVERFLOW, HALF_WAD, WAD } from "../../../libraries/Constants.sol";

import { CallerBound } from "../../base/CallerBound.sol";

/// @title CGBM
/// @notice A base function that transforms a continuous prediction into a log return.
/// @dev REPORTING-CADENCE SENSITIVITY: state evolves per report (each sample decays the EMAs and adds a
/// full sample to effectiveN), so several lower-confidence reports are not economically equivalent
/// to one aggregated report carrying the same information. Canonical reporting intervals and
/// aggregation rules must be enforced by the signing/relaying pipeline; a relayer with discretion
/// over report granularity or cadence can influence the path of the index.
/// @dev ACCEPTED ROUNDING LIMITS: pHat and oneMinusPHat are two independent floor divisions, so their
/// sum can be WAD - 1 (a one-wei probability deficit); deriving one side as WAD - pHat would assign
/// every remainder to a single branch and risk a larger systematic bias than the deficit itself.
/// Separately, a sufficiently long one-sided run can decay the opposite directional mass until pHat
/// rounds to exactly 0 or 1, after which further same-direction reports produce no latent movement
/// until an opposite report arrives -- the terminal rounding point of CGBM's intentionally
/// diminishing same-direction response (reaching it takes thousands of consecutive max-confidence
/// reports under production-style parameters).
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
    /// signal (binary-sign behavior); DGBM is the explicit binary-mode base function.
    error InvalidAlpha();
    /// @notice Thrown when initialSigmaRatio == 0 or its squared variance prior (fSqDown) rounds to zero.
    error InvalidInitialSigmaRatio();
    /// @notice Thrown when minVariance is zero, so large that the floored sigma rounds to zero (a frozen
    /// beacon), or so small that the floored sigma exceeds the safe per-report latent delta.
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
    /// predictions cannot drive the variance to zero and revert. Scaled by WAD.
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
    /// @notice Per-update price-neutral (Itô) correction c_t from the last zDelta, for the unbounded
    /// pairing. The beacon subtracts it so E[exp(dz - c_t) | F] = 1. Scaled by WAD (signed).
    int256 public override driftCorrection;

    /*//////////////////////////////////////////////////////////////////////////
                                   CONSTRUCTOR
    //////////////////////////////////////////////////////////////////////////*/

    /// @notice Initializes CGBM configuration.
    /// @dev All scalar parameters are scaled by WAD. `binder` is the only address allowed to call bind().
    /// @param sigmaBase The base per-report volatility parameter, scaled by 1e18.
    /// @param scalingFactor The multiplier applied to base volatility, scaled by 1e18.
    /// @param alpha The confidence-magnitude exponent, scaled by 1e18.
    /// @param decay The fraction of prior state retained per accepted report, scaled by 1e18.
    /// @param initialSigmaRatio The initial negative-to-positive magnitude ratio, scaled by 1e18.
    /// @param minVariance The nonzero variance floor used to bound adaptive volatility, scaled by 1e18.
    /// @param binder The address permitted to bind this component to its parent.
    constructor(
        uint256 sigmaBase,
        uint256 scalingFactor,
        uint256 alpha,
        uint256 decay,
        uint256 initialSigmaRatio,
        uint256 minVariance,
        address binder
    )
        CallerBound(binder)
    {
        require(sigmaBase != 0, InvalidSigmaBase());
        require(scalingFactor != 0, InvalidScalingFactor());
        require(alpha != 0, InvalidAlpha());
        // decay == 0 clears prior state on every update
        require(decay != 0 && decay <= WAD, InvalidDecay());
        require(initialSigmaRatio != 0, InvalidInitialSigmaRatio());
        require(minVariance != 0, InvalidMinVariance());

        SCALED_SIGMA_BASE = sigmaBase.mulWad(scalingFactor);
        // reject derived dust: a zero scaled base sigma can never produce a nonzero return
        require(SCALED_SIGMA_BASE != 0, InvalidScaledSigmaBase());

        // Sigma at the variance floor is the LARGEST sigma any report can use (varianceFactor is floored at
        // minVariance). Reject configs where that ceiling is degenerate: a floored sigma of zero freezes
        // every report, and a floored sigma above the transform-safe z domain lets a single report's latent
        // delta traverse the entire supported exponentiation range. Deeper transform/price-domain validation
        // belongs in deployment tooling.
        uint256 sigmaAtFloor = SCALED_SIGMA_BASE.divWad(minVariance.sqrtWad());
        require(sigmaAtFloor != 0 && sigmaAtFloor <= uint256(EXP_OVERFLOW), InvalidMinVariance());

        ALPHA = alpha.toInt256();
        DECAY = decay;
        MIN_VARIANCE = minVariance;

        mUp = WAD;
        mDown = initialSigmaRatio;
        fSqUp = WAD;
        fSqDown = initialSigmaRatio.mulWad(initialSigmaRatio);
        // reject a dust initialSigmaRatio whose squared variance prior rounds to zero
        require(fSqDown != 0, InvalidInitialSigmaRatio());
        effectiveN = WAD;
    }

    /*//////////////////////////////////////////////////////////////////////////
                               COMPONENT INTERFACE
    //////////////////////////////////////////////////////////////////////////*/

    /// @inheritdoc IBaseFn
    /// @dev Prices each observation from a shared pre-observation snapshot: pHat and sigma are derived before
    /// the current sample is folded in, so the positive and negative counterfactual branches use the same
    /// values, the probability-weighted latent update is neutral (E[dz | state] == 0), AND the variance
    /// factor ((1 - pHat)^2 * fSqUp + pHat^2 * fSqDown) / effectiveN is the online estimate of the
    /// symmetric formula's conditional second moment, so sigma = SCALED_SIGMA_BASE / sqrt(varianceFactor)
    /// normalizes E[(dz)^2 | state] to sigmaBase^2. Both hold exactly in the accurate-estimator limit; the
    /// residual is the estimator's own O(1 / effectiveN) tracking error, which vanishes as memory grows.
    /// The sample is incorporated into the accumulators only after pricing, for the next report.
    /// Zero LATENT drift is not zero PRICE drift under a nonlinear transform. Unbounded
    /// (initialIndex * e^z) is meant to be a price-martingale but is not -- exp is convex, so
    /// E[exp(dz)] > 1 (Jensen) and the price drifts upward; prefer Bounded or keep per-update moves
    /// small. Bounded (sigmoid) is intentionally not a price-martingale: its curvature mean-reverts
    /// toward the midpoint (the desired behavior), the only caveat being a thin near-midpoint band
    /// where the guarantee is unproven and curvature ~ 0, hence negligible.
    function zDelta(uint256 prediction) external override returns (int256) {
        _checkAuthorizedCaller();

        require(prediction <= WAD, InvalidPrediction());
        // when prediction equals 0.5, treated as negative
        bool pos = prediction > HALF_WAD;

        // normalize prediction from [0, 1] -> [-1, 1], then take absolute value (|2 * prediction - 1|)
        uint256 normP = pos ? (2 * prediction - WAD) : (WAD - 2 * prediction);
        // magnitude = normP^α. normP == 0 at the neutral prediction (HALF_WAD); 0^ALPHA == 0, but
        // powWad(0) reverts via ln(0), so handle it explicitly as a zero-magnitude (no-signal) sample.
        uint256 m = normP == 0 ? 0 : normP.toInt256().powWad(ALPHA).toUint256();

        // A prediction whose squared magnitude rounds to zero -- the exact-neutral sample (m == 0) or a dust
        // magnitude below the minimum representable square -- carries no usable signal. Return zero WITHOUT
        // mutating any accumulator: advancing the directional sums / effectiveN while the squared sums get no
        // contribution shrinks the estimated variance and silently amplifies a later directional update.
        uint256 mSq = m.mulWad(m);
        if (mSq == 0) {
            driftCorrection = 0;
            return 0;
        }

        // Age the estimator one step (time-based decay), independent of the observation's direction.
        mUp = DECAY.mulWad(mUp);
        mDown = DECAY.mulWad(mDown);
        fSqUp = DECAY.mulWad(fSqUp);
        fSqDown = DECAY.mulWad(fSqDown);
        effectiveN = DECAY.mulWad(effectiveN);

        // Shared pre-observation snapshot: pHat and sigma are derived BEFORE this sample is folded in, so both
        // counterfactual branches price off the same state and the probability-weighted latent update is
        // neutral: E[dz | state] = pHat * (+m*sigma*(1 - pHat)) + (1 - pHat) * (-m*sigma*pHat) = 0.
        // A near-memoryless decay can round both masses to zero after aging, leaving no directional history to
        // price from; fall back to a neutral prior (pHat = 0.5) rather than dividing by zero on mTotal. The
        // shared-snapshot neutrality still holds (0.5*(+m*sigma*0.5) + 0.5*(-m*sigma*0.5) == 0).
        uint256 mTotal = mUp + mDown;
        uint256 pHat = mTotal == 0 ? HALF_WAD : mUp.divWad(mTotal);
        uint256 oneMinusPHat = mTotal == 0 ? HALF_WAD : mDown.divWad(mTotal);

        // varianceFactor = ((1 - pHat)^2 * fSqUp + pHat^2 * fSqDown) / effectiveN
        uint256 varianceFactor =
            (oneMinusPHat.mulWad(oneMinusPHat).mulWad(fSqUp) + pHat.mulWad(pHat).mulWad(fSqDown)).divWad(effectiveN);
        // the raw factor is the online estimate of E[m^2 * branch^2 | F]; the floor below only guards sigma
        uint256 rawVarianceFactor = varianceFactor;

        // floor the variance so a one-sided or all-neutral run cannot round it to zero and revert divWad below
        if (varianceFactor < MIN_VARIANCE) varianceFactor = MIN_VARIANCE;

        // sigma = sigmaBase * scalingFactor / sqrt(varianceFactor)
        uint256 sigma = SCALED_SIGMA_BASE.divWad(varianceFactor.sqrtWad());

        // second-order price-neutral (Itô) correction for the unbounded pairing:
        // c_t = 0.5 * E[dz^2 | F] = 0.5 * sigma^2 * rawVarianceFactor. Under variance scaling this reduces to
        // the constant 0.5 * SCALED_SIGMA_BASE^2. The exact c_t needs the full magnitude distribution, which
        // the estimator does not track, so this is second order. The beacon subtracts it only when the
        // transform opts in.
        driftCorrection = (sigma.mulWad(sigma).mulWad(rawVarianceFactor) / 2).toInt256();

        // symmetric return, priced off the shared snapshot:
        // positive: magnitude * sigma * (1 - pHat); negative: -magnitude * sigma * pHat
        uint256 mSigma = m.mulWad(sigma);
        int256 delta = pos ? mSigma.mulWad(oneMinusPHat).toInt256() : -mSigma.mulWad(pHat).toInt256();

        // Fold the observation into the accumulators AFTER pricing, for the next report.
        pos ? mUp += m : mDown += m;
        pos ? fSqUp += mSq : fSqDown += mSq;
        effectiveN += WAD;

        return delta;
    }
}
