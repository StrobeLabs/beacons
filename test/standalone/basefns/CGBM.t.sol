// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { CGBM } from "../../../src/core/standalone/basefns/CGBM.sol";
import { HALF_WAD, WAD } from "../../../src/libraries/Constants.sol";
import { Test } from "forge-std/Test.sol";

contract CGBMTest is Test {
    uint256 internal constant _SIGMA_BASE = 0.1e18;
    uint256 internal constant _SCALING_FACTOR = WAD;
    uint256 internal constant _ALPHA = WAD / 2;
    uint256 internal constant _INITIAL_SIGMA_RATIO = WAD;
    // floored sigma = _SIGMA_BASE / sqrt(_MIN_VARIANCE) = 0.1 / 0.01 = 10, within the safe per-report bound
    uint256 internal constant _MIN_VARIANCE = 1e14;

    function _newBound(uint256 decay) internal returns (CGBM cgbm) {
        cgbm = new CGBM(_SIGMA_BASE, _SCALING_FACTOR, _ALPHA, decay, _INITIAL_SIGMA_RATIO, _MIN_VARIANCE, address(this));
        cgbm.bind(address(this));
    }

    function test_Constructor_RevertsOnZeroMinVariance() public {
        vm.expectRevert(CGBM.InvalidMinVariance.selector);
        new CGBM(_SIGMA_BASE, _SCALING_FACTOR, _ALPHA, 0.9e18, _INITIAL_SIGMA_RATIO, 0, address(this));
    }

    /// @dev L-01: reject derived-value dust configs that would otherwise be degenerate.
    function test_Constructor_RevertsOnZeroDecay() public {
        vm.expectRevert(CGBM.InvalidDecay.selector);
        new CGBM(_SIGMA_BASE, _SCALING_FACTOR, _ALPHA, 0, _INITIAL_SIGMA_RATIO, _MIN_VARIANCE, address(this));
    }

    function test_Constructor_RevertsOnDecayAboveWad() public {
        vm.expectRevert(CGBM.InvalidDecay.selector);
        new CGBM(_SIGMA_BASE, _SCALING_FACTOR, _ALPHA, WAD + 1, _INITIAL_SIGMA_RATIO, _MIN_VARIANCE, address(this));
    }

    function test_Constructor_RevertsOnDustScaledSigmaBase() public {
        // sigmaBase * scalingFactor / WAD = 1 * 1 / 1e18 = 0
        vm.expectRevert(CGBM.InvalidScaledSigmaBase.selector);
        new CGBM(1, 1, _ALPHA, 0.9e18, _INITIAL_SIGMA_RATIO, _MIN_VARIANCE, address(this));
    }

    function test_Constructor_RevertsOnDustInitialSigmaRatio() public {
        // initialSigmaRatio^2 / WAD = 1e8 * 1e8 / 1e18 = 0, so the variance prior fSqDown rounds to zero
        vm.expectRevert(CGBM.InvalidInitialSigmaRatio.selector);
        new CGBM(_SIGMA_BASE, _SCALING_FACTOR, _ALPHA, 0.9e18, 1e8, _MIN_VARIANCE, address(this));
    }

    /// @dev A zero exponent makes every non-neutral prediction a magnitude-one signal (binary-sign mode);
    /// DGBM is the explicit binary base function, so CGBM rejects the configuration.
    function test_Constructor_RevertsOnZeroAlpha() public {
        vm.expectRevert(CGBM.InvalidAlpha.selector);
        new CGBM(_SIGMA_BASE, _SCALING_FACTOR, 0, 0.9e18, _INITIAL_SIGMA_RATIO, _MIN_VARIANCE, address(this));
    }

    /// @dev A dust minVariance lets the floored sigma exceed the transform-safe z domain: a single report
    /// could produce a latent delta spanning the whole exponentiation range. (1e6 was this suite's own
    /// previous constant: floored sigma = 0.1 / sqrt(1e-12) = 1e5 >> EXP_OVERFLOW.)
    function test_Constructor_RevertsOnMinVarianceTooSmall() public {
        vm.expectRevert(CGBM.InvalidMinVariance.selector);
        new CGBM(_SIGMA_BASE, _SCALING_FACTOR, _ALPHA, 0.9e18, _INITIAL_SIGMA_RATIO, 1e6, address(this));
    }

    /// @dev A huge minVariance rounds the floored sigma to zero, freezing every report.
    function test_Constructor_RevertsOnMinVarianceFreezingSigma() public {
        // scaledSigmaBase = 1e6; sqrtWad(1e31) ~ 3.16e24; divWad(1e6, 3.16e24) == 0
        vm.expectRevert(CGBM.InvalidMinVariance.selector);
        new CGBM(1e6, WAD, _ALPHA, 0.9e18, _INITIAL_SIGMA_RATIO, 1e31, address(this));
    }

    /// @dev M01: the neutral prediction (HALF_WAD) is a valid, zero-magnitude sample, not a revert.
    function test_ZDelta_NeutralPrediction_ReturnsZeroNoRevert() public {
        CGBM cgbm = _newBound(0.9e18);
        assertEq(cgbm.zDelta(HALF_WAD), int256(0));
        assertEq(cgbm.zDelta(HALF_WAD), int256(0)); // repeatable
    }

    /// @dev M01: a run of neutral predictions stays a no-op and never reverts on powWad(0).
    function test_ZDelta_NeutralStreak_NoRevert() public {
        CGBM cgbm = _newBound(0.9e18);
        for (uint256 i = 0; i < 30; i++) {
            assertEq(cgbm.zDelta(HALF_WAD), int256(0));
        }
    }

    /// @dev M02: a long one-sided streak with fast decay drives the opposite variance side to zero;
    /// without the floor sigma's divWad reverts. The floor keeps the variance (and sigma) finite.
    function test_ZDelta_OneSidedStreak_NoRevert() public {
        CGBM cgbm = _newBound(0.5e18);
        int256 delta;
        for (uint256 i = 0; i < 100; i++) {
            delta = cgbm.zDelta(WAD);
        }
        assertGe(delta, 0);
    }

    // ---- no-signal predictions must not corrupt the variance estimator ----

    // with _ALPHA == WAD the magnitude is linear in normP, so HALF_WAD + 1 gives m == 2 and mSq == 0 (dust).
    uint256 internal constant _DUST_PREDICTION = HALF_WAD + 1;

    function _newBoundAlpha(uint256 decay, uint256 alpha) internal returns (CGBM cgbm) {
        cgbm = new CGBM(_SIGMA_BASE, _SCALING_FACTOR, alpha, decay, _INITIAL_SIGMA_RATIO, _MIN_VARIANCE, address(this));
        cgbm.bind(address(this));
    }

    function _assertStateUnchanged(
        CGBM cgbm,
        uint256 mUp,
        uint256 mDown,
        uint256 fSqUp,
        uint256 fSqDown,
        uint256 effectiveN
    )
        internal
        view
    {
        assertEq(cgbm.mUp(), mUp, "mUp mutated");
        assertEq(cgbm.mDown(), mDown, "mDown mutated");
        assertEq(cgbm.fSqUp(), fSqUp, "fSqUp mutated");
        assertEq(cgbm.fSqDown(), fSqDown, "fSqDown mutated");
        assertEq(cgbm.effectiveN(), effectiveN, "effectiveN mutated");
    }

    /// @dev An exact-neutral prediction (m == 0) returns zero and mutates no accumulator.
    function test_ZDelta_NeutralPrediction_DoesNotMutateState() public {
        CGBM cgbm = _newBound(0.9e18);
        uint256 mUp = cgbm.mUp();
        uint256 mDown = cgbm.mDown();
        uint256 fSqUp = cgbm.fSqUp();
        uint256 fSqDown = cgbm.fSqDown();
        uint256 effectiveN = cgbm.effectiveN();
        assertEq(cgbm.zDelta(HALF_WAD), int256(0));
        _assertStateUnchanged(cgbm, mUp, mDown, fSqUp, fSqDown, effectiveN);
    }

    /// @dev A dust prediction (m != 0 but m*m rounds to zero) returns zero and mutates no accumulator.
    function test_ZDelta_DustPrediction_DoesNotMutateState() public {
        CGBM cgbm = _newBoundAlpha(0.9e18, WAD);
        uint256 mUp = cgbm.mUp();
        uint256 mDown = cgbm.mDown();
        uint256 fSqUp = cgbm.fSqUp();
        uint256 fSqDown = cgbm.fSqDown();
        uint256 effectiveN = cgbm.effectiveN();
        assertEq(cgbm.zDelta(_DUST_PREDICTION), int256(0));
        _assertStateUnchanged(cgbm, mUp, mDown, fSqUp, fSqDown, effectiveN);
    }

    /// @dev No-signal priming (neutral + dust) must not amplify a later directional update. Against the
    /// pre-fix code the primed accumulators shrink the variance and inflate this delta.
    function test_ZDelta_NoSignalPriming_DoesNotAmplify() public {
        int256 baseline = _newBoundAlpha(0.99e18, WAD).zDelta(WAD);

        CGBM primed = _newBoundAlpha(0.99e18, WAD);
        for (uint256 i = 0; i < 50; i++) {
            assertEq(primed.zDelta(HALF_WAD), int256(0));
            assertEq(primed.zDelta(_DUST_PREDICTION), int256(0));
        }
        assertEq(primed.zDelta(WAD), baseline, "no-signal priming changed the directional update");
    }

    /// @dev From a shared (asymmetric) pre-observation state, the positive and negative counterfactual branch
    /// returns are probability-weighted neutral: pHat*deltaPos + (1 - pHat)*deltaNeg == 0. Against the
    /// pre-fix code the two branches used different post-update pHat/sigma and this sum was materially
    /// nonzero (expected latent movement pointed away from zero).
    function test_ZDelta_CounterfactualBranchesAreNeutral() public {
        // prime two identical CGBMs into the same asymmetric state
        CGBM a = _newBound(0.9e18);
        CGBM b = _newBound(0.9e18);
        for (uint256 i = 0; i < 5; i++) {
            a.zDelta(0.8e18);
            b.zDelta(0.8e18);
        }

        // shared pre-observation pHat (decay-invariant, so readable from the public masses)
        uint256 pHat = a.mUp() * WAD / (a.mUp() + a.mDown());
        assertGt(pHat, HALF_WAD, "priming must make the state asymmetric");

        // same magnitude on both sides: HALF_WAD + 0.3 (positive) vs HALF_WAD - 0.3 (negative)
        int256 deltaPos = a.zDelta(HALF_WAD + 0.3e18);
        int256 deltaNeg = b.zDelta(HALF_WAD - 0.3e18);

        int256 weighted = (int256(pHat) * deltaPos + int256(WAD - pHat) * deltaNeg) / int256(WAD);
        assertApproxEqAbs(weighted, int256(0), 1e9, "probability-weighted branch update must be ~0");
    }

    /// @dev Regression for the pre-observation snapshot reorder (H-08/H-10): a near-memoryless decay can
    /// round both masses to zero after aging, so the snapshot's mTotal is 0. This must fall back to a
    /// neutral prior (pHat = 0.5) instead of reverting on divWad(0) -- and the fallback must preserve the
    /// shared-snapshot neutrality the reorder restored (0.5*deltaPos + 0.5*deltaNeg == 0).
    function test_ZDelta_ZeroMassSnapshot_NeutralPriorNoRevert() public {
        // decay = 1 wei (~memoryless): after one partial-confidence report, the next aging rounds both
        // mUp and mDown to zero.
        CGBM a = _newBound(1);
        CGBM b = _newBound(1);
        a.zDelta(0.9e18); // prime both identically into the zero-mass state
        b.zDelta(0.9e18);

        // the second report's snapshot sees mTotal == 0 -> neutral prior, no revert
        int256 deltaPos = a.zDelta(0.9e18); // x > 0
        int256 deltaNeg = b.zDelta(0.1e18); // x < 0, same |x|
        assertGt(deltaPos, 0);
        assertLt(deltaNeg, 0);
        // pHat = 0.5 fallback keeps the weighted branch update at 0 exactly (H-08 neutrality preserved)
        assertEq(deltaPos + deltaNeg, 0, "neutral prior must keep the weighted branch update at 0");
    }

    /// @dev From any reachable pre-state, a stronger same-direction prediction must never produce a SMALLER
    /// latent move than a weaker one. Folding the current sample into the variance BEFORE pricing could
    /// shrink sigma by more than the larger magnitude grew the return, inverting confidence ordering; the
    /// pre-observation snapshot removes the sample's effect on sigma/pHat, so the move is proportional to
    /// the magnitude alone. Two beacons replay an identical fuzzed history into a shared pre-state, then
    /// each takes one same-direction report; the more confident report's |zDelta| must dominate.
    function testFuzz_SameDirectionMagnitude_MonotonicInConfidence(
        uint256 decay,
        uint256[8] memory history,
        uint256 magWeak,
        uint256 magStrong,
        bool positive
    )
        public
    {
        decay = bound(decay, 1, WAD); // full valid decay range, including the near-memoryless regime
        CGBM weak = _newBound(decay);
        CGBM strong = _newBound(decay);

        // replay an identical arbitrary history on both instances -> identical reachable pre-state
        for (uint256 i = 0; i < history.length; i++) {
            uint256 p = bound(history[i], 0, WAD);
            weak.zDelta(p);
            strong.zDelta(p);
        }

        // Two same-direction confidences with magStrong >= magWeak. normP = |2p - WAD| is the confidence
        // magnitude; map it back onto one side of HALF_WAD so both reports share a direction. With p =
        // HALF_WAD +/- n/2, normP == n rounded down to even, which stays monotonic in n.
        uint256 nWeak = bound(magWeak, 1, WAD);
        uint256 nStrong = bound(magStrong, nWeak, WAD);
        uint256 predWeak = positive ? HALF_WAD + nWeak / 2 : HALF_WAD - nWeak / 2;
        uint256 predStrong = positive ? HALF_WAD + nStrong / 2 : HALF_WAD - nStrong / 2;

        // identical pre-state -> sigma and pHat are shared, so the move depends only on the confidence
        uint256 moveWeak = _abs(weak.zDelta(predWeak));
        uint256 moveStrong = _abs(strong.zDelta(predStrong));

        assertGe(moveStrong, moveWeak, "stronger same-direction prediction must not move the index less");
    }

    function _abs(int256 x) private pure returns (uint256) {
        return x < 0 ? uint256(-x) : uint256(x);
    }
}
