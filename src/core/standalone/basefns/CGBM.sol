// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { FixedPointMathLib } from "solady/src/utils/FixedPointMathLib.sol";
import { SafeCastLib } from "solady/src/utils/SafeCastLib.sol";

import { IBaseFn } from "../../../interfaces/IBaseFn.sol";

import { EXP_OVERFLOW, HALF_WAD, WAD } from "../../../libraries/Constants.sol";

import { CallerBound } from "../../base/CallerBound.sol";

/// @title CGBM
/// @notice Converts a continuous prediction into a log return.
/// @dev Each report with a nonzero squared magnitude decays the running sums and counts as one sample.
/// Splitting one observation across reports can change the index. The signer and relayer must agree on
/// reporting intervals and aggregation rules.
/// @dev The two branch probabilities round down independently. Their sum can fall one wei short of WAD.
/// Assigning the remainder to either branch would consistently favor that branch. After a long run in one
/// direction, the opposite mass can round to zero. Further reports in the same direction then return zero
/// until an opposite report arrives.
contract CGBM is CallerBound, IBaseFn {
    using FixedPointMathLib for *;
    using SafeCastLib for *;

    /// @notice Thrown when sigmaBase == 0.
    error InvalidSigmaBase();
    /// @notice Thrown when scalingFactor == 0.
    error InvalidScalingFactor();
    /// @notice The decay factor is zero or exceeds WAD.
    error InvalidDecay();
    /// @notice A zero exponent would give every non-neutral prediction the same magnitude.
    error InvalidAlpha();
    /// @notice Thrown when initialSigmaRatio == 0 or its squared variance prior (fSqDown) rounds to zero.
    error InvalidInitialSigmaRatio();
    /// @notice The variance floor is zero, or the maximum sigma rounds to zero or exceeds EXP_OVERFLOW.
    error InvalidMinVariance();
    /// @notice The product of base volatility and its multiplier rounds to zero.
    error InvalidScaledSigmaBase();

    /// @notice Base volatility after applying the scaling factor, in WAD.
    uint256 public immutable SCALED_SIGMA_BASE;
    /// @notice Power-law exponent in WAD.
    int256 public immutable ALPHA;
    /// @notice Fraction of each running sum retained per signal, in WAD. WAD keeps the full sum.
    uint256 public immutable DECAY;
    /// @notice Minimum variance factor in WAD. The floor caps sigma when the estimated variance approaches
    /// zero.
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
    /// @notice Second-order estimate of the drift correction for the last signal, in signed WAD. A no-signal
    /// report resets it to zero.
    int256 public override driftCorrection;

    /*//////////////////////////////////////////////////////////////////////////
                                   CONSTRUCTOR
    //////////////////////////////////////////////////////////////////////////*/

    /// @notice Sets the volatility parameters and seeds the directional estimates.
    /// @dev Only the binder can bind the base function to its caller.
    /// @param sigmaBase The base per-report volatility parameter, scaled by 1e18.
    /// @param scalingFactor The multiplier applied to base volatility, scaled by 1e18.
    /// @param alpha The confidence-magnitude exponent, scaled by 1e18.
    /// @param decay The fraction of prior state retained per nonzero signal, scaled by 1e18.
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
        require(decay != 0 && decay <= WAD, InvalidDecay());
        require(initialSigmaRatio != 0, InvalidInitialSigmaRatio());
        require(minVariance != 0, InvalidMinVariance());

        SCALED_SIGMA_BASE = sigmaBase.mulWad(scalingFactor);
        require(SCALED_SIGMA_BASE != 0, InvalidScaledSigmaBase());

        // Sigma reaches its maximum at the variance floor. A zero maximum prevents any index movement. The
        // upper limit keeps a single raw return within the positive exponent bound.
        uint256 sigmaAtFloor = SCALED_SIGMA_BASE.divWad(minVariance.sqrtWad());
        require(sigmaAtFloor != 0 && sigmaAtFloor <= uint256(EXP_OVERFLOW), InvalidMinVariance());

        ALPHA = alpha.toInt256();
        DECAY = decay;
        MIN_VARIANCE = minVariance;

        mUp = WAD;
        mDown = initialSigmaRatio;
        fSqUp = WAD;
        fSqDown = initialSigmaRatio.mulWad(initialSigmaRatio);
        require(fSqDown != 0, InvalidInitialSigmaRatio());
        effectiveN = WAD;
    }

    /*//////////////////////////////////////////////////////////////////////////
                               COMPONENT INTERFACE
    //////////////////////////////////////////////////////////////////////////*/

    /// @inheritdoc IBaseFn
    /// @dev Both directions use the probability and volatility estimates from before this observation. For a
    /// fixed magnitude, the probability-weighted log return is zero under the estimated probabilities, up to
    /// rounding. The variance estimate sets sigma to target SCALED_SIGMA_BASE squared as the conditional
    /// second moment, subject to the variance floor and estimation error. Unbounded uses driftCorrection to
    /// approximate the price drift introduced by exponentiation. Bounded keeps the raw log return.
    function zDelta(uint256 prediction) external override returns (int256) {
        _checkAuthorizedCaller();

        require(prediction <= WAD, InvalidPrediction());
        bool pos = prediction > HALF_WAD;

        // The distance from a neutral prediction is |2p - 1| in WAD.
        uint256 normP = pos ? (2 * prediction - WAD) : (WAD - 2 * prediction);
        // powWad uses ln and cannot take zero. The neutral prediction has magnitude zero for every valid
        // alpha.
        uint256 m = normP == 0 ? 0 : normP.toInt256().powWad(ALPHA).toUint256();

        // A squared magnitude of zero adds nothing to the variance numerator. Counting it as a sample would
        // lower the estimate and amplify later returns.
        uint256 mSq = m.mulWad(m);
        if (mSq == 0) {
            driftCorrection = 0;
            return 0;
        }

        // Apply one decay step per signal.
        mUp = DECAY.mulWad(mUp);
        mDown = DECAY.mulWad(mDown);
        fSqUp = DECAY.mulWad(fSqUp);
        fSqDown = DECAY.mulWad(fSqDown);
        effectiveN = DECAY.mulWad(effectiveN);

        // If decay rounds both masses to zero, give both directions probability one half.
        uint256 mTotal = mUp + mDown;
        uint256 pHat = mTotal == 0 ? HALF_WAD : mUp.divWad(mTotal);
        uint256 oneMinusPHat = mTotal == 0 ? HALF_WAD : mDown.divWad(mTotal);

        // varianceFactor = ((1 - pHat)^2 * fSqUp + pHat^2 * fSqDown) / effectiveN
        uint256 varianceFactor =
            (oneMinusPHat.mulWad(oneMinusPHat).mulWad(fSqUp) + pHat.mulWad(pHat).mulWad(fSqDown)).divWad(effectiveN);
        // Use the unfloored second moment for the drift correction.
        uint256 rawVarianceFactor = varianceFactor;

        if (varianceFactor < MIN_VARIANCE) varianceFactor = MIN_VARIANCE;

        uint256 sigma = SCALED_SIGMA_BASE.divWad(varianceFactor.sqrtWad());

        // Approximate ln E[exp(dz)] by half the conditional second moment. An exact correction would require
        // the full magnitude distribution.
        driftCorrection = (sigma.mulWad(sigma).mulWad(rawVarianceFactor) / 2).toInt256();

        uint256 mSigma = m.mulWad(sigma);
        int256 delta = pos ? mSigma.mulWad(oneMinusPHat).toInt256() : -mSigma.mulWad(pHat).toInt256();

        // Record this signal for the next report.
        pos ? mUp += m : mDown += m;
        pos ? fSqUp += mSq : fSqDown += mSq;
        effectiveN += WAD;

        return delta;
    }
}
