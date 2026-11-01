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
    // The maximum sigma is 10 at the variance floor of 0.0001.
    uint256 internal constant _MIN_VARIANCE = 1e14;

    function _newBound(uint256 decay) internal returns (CGBM cgbm) {
        cgbm = new CGBM(_SIGMA_BASE, _SCALING_FACTOR, _ALPHA, decay, _INITIAL_SIGMA_RATIO, _MIN_VARIANCE, address(this));
        cgbm.bind(address(this));
    }

    function test_Constructor_RevertsOnZeroMinVariance() public {
        vm.expectRevert(CGBM.InvalidMinVariance.selector);
        new CGBM(_SIGMA_BASE, _SCALING_FACTOR, _ALPHA, 0.9e18, _INITIAL_SIGMA_RATIO, 0, address(this));
    }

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

    /// @dev A zero exponent would give every non-neutral prediction magnitude one.
    function test_Constructor_RevertsOnZeroAlpha() public {
        vm.expectRevert(CGBM.InvalidAlpha.selector);
        new CGBM(_SIGMA_BASE, _SCALING_FACTOR, 0, 0.9e18, _INITIAL_SIGMA_RATIO, _MIN_VARIANCE, address(this));
    }

    /// @dev At this variance floor, the maximum sigma is 100,000, above EXP_OVERFLOW in unscaled units.
    function test_Constructor_RevertsOnMinVarianceTooSmall() public {
        vm.expectRevert(CGBM.InvalidMinVariance.selector);
        new CGBM(_SIGMA_BASE, _SCALING_FACTOR, _ALPHA, 0.9e18, _INITIAL_SIGMA_RATIO, 1e6, address(this));
    }

    /// @dev This variance floor rounds the maximum sigma to zero.
    function test_Constructor_RevertsOnMinVarianceFreezingSigma() public {
        // scaledSigmaBase = 1e6; sqrtWad(1e31) ~ 3.16e24; divWad(1e6, 3.16e24) == 0
        vm.expectRevert(CGBM.InvalidMinVariance.selector);
        new CGBM(1e6, WAD, _ALPHA, 0.9e18, _INITIAL_SIGMA_RATIO, 1e31, address(this));
    }

    function test_ZDelta_NeutralPrediction_ReturnsZeroNoRevert() public {
        CGBM cgbm = _newBound(0.9e18);
        assertEq(cgbm.zDelta(HALF_WAD), int256(0));
        assertEq(cgbm.zDelta(HALF_WAD), int256(0));
    }

    function test_ZDelta_NeutralStreak_NoRevert() public {
        CGBM cgbm = _newBound(0.9e18);
        for (uint256 i = 0; i < 30; i++) {
            assertEq(cgbm.zDelta(HALF_WAD), int256(0));
        }
    }

    /// @dev A long run in one direction can round the opposite variance contribution to zero. The variance
    /// floor keeps the denominator positive.
    function test_ZDelta_OneSidedStreak_NoRevert() public {
        CGBM cgbm = _newBound(0.5e18);
        int256 delta;
        for (uint256 i = 0; i < 100; i++) {
            delta = cgbm.zDelta(WAD);
        }
        assertGe(delta, 0);
    }

    // With alpha equal to WAD, this prediction gives magnitude 2 and a squared magnitude that rounds to zero.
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

    /// @dev Neutral reports and reports whose squared magnitude rounds to zero must preserve the next
    /// directional return.
    function test_ZDelta_NoSignalPriming_DoesNotAmplify() public {
        int256 baseline = _newBoundAlpha(0.99e18, WAD).zDelta(WAD);

        CGBM primed = _newBoundAlpha(0.99e18, WAD);
        for (uint256 i = 0; i < 50; i++) {
            assertEq(primed.zDelta(HALF_WAD), int256(0));
            assertEq(primed.zDelta(_DUST_PREDICTION), int256(0));
        }
        assertEq(primed.zDelta(WAD), baseline, "no-signal priming changed the directional update");
    }

    /// @dev Opposite predictions of equal magnitude use the same prior probability and volatility. Their
    /// probability-weighted returns should cancel within rounding tolerance.
    function test_ZDelta_CounterfactualBranchesAreNeutral() public {
        CGBM a = _newBound(0.9e18);
        CGBM b = _newBound(0.9e18);
        for (uint256 i = 0; i < 5; i++) {
            a.zDelta(0.8e18);
            b.zDelta(0.8e18);
        }

        // Estimate the prior before either instance receives the test observation.
        uint256 pHat = a.mUp() * WAD / (a.mUp() + a.mDown());
        assertGt(pHat, HALF_WAD, "priming must make the state asymmetric");

        int256 deltaPos = a.zDelta(HALF_WAD + 0.3e18);
        int256 deltaNeg = b.zDelta(HALF_WAD - 0.3e18);

        int256 weighted = (int256(pHat) * deltaPos + int256(WAD - pHat) * deltaNeg) / int256(WAD);
        assertApproxEqAbs(weighted, int256(0), 1e9, "probability-weighted branch update must be ~0");
    }

    /// @dev If decay rounds both masses to zero, the prior gives both directions equal weight. Equal and
    /// opposite signals should then yield opposite returns of the same magnitude.
    function test_ZDelta_ZeroMassSnapshot_NeutralPriorNoRevert() public {
        // After one partial-confidence report, a decay of one wei rounds both masses to zero on the next
        // report.
        CGBM a = _newBound(1);
        CGBM b = _newBound(1);
        a.zDelta(0.9e18);
        b.zDelta(0.9e18);

        int256 deltaPos = a.zDelta(0.9e18); // x > 0
        int256 deltaNeg = b.zDelta(0.1e18); // x < 0, same |x|
        assertGt(deltaPos, 0);
        assertLt(deltaNeg, 0);
        assertEq(deltaPos + deltaNeg, 0, "neutral prior must keep the weighted branch update at 0");
    }

    /// @dev Two instances receive the same history and then different confidences in the same direction. The
    /// larger confidence must produce at least as large an absolute return.
    function testFuzz_SameDirectionMagnitude_MonotonicInConfidence(
        uint256 decay,
        uint256[8] memory history,
        uint256 magWeak,
        uint256 magStrong,
        bool positive
    )
        public
    {
        decay = bound(decay, 1, WAD);
        CGBM weak = _newBound(decay);
        CGBM strong = _newBound(decay);

        for (uint256 i = 0; i < history.length; i++) {
            uint256 p = bound(history[i], 0, WAD);
            weak.zDelta(p);
            strong.zDelta(p);
        }

        // Place both predictions on the same side of HALF_WAD. Integer division rounds odd magnitudes down
        // and preserves their order.
        uint256 nWeak = bound(magWeak, 1, WAD);
        uint256 nStrong = bound(magStrong, nWeak, WAD);
        uint256 predWeak = positive ? HALF_WAD + nWeak / 2 : HALF_WAD - nWeak / 2;
        uint256 predStrong = positive ? HALF_WAD + nStrong / 2 : HALF_WAD - nStrong / 2;

        uint256 moveWeak = _abs(weak.zDelta(predWeak));
        uint256 moveStrong = _abs(strong.zDelta(predStrong));

        assertGe(moveStrong, moveWeak, "stronger same-direction prediction must not move the index less");
    }

    function _abs(int256 x) private pure returns (uint256) {
        return x < 0 ? uint256(-x) : uint256(x);
    }
}
