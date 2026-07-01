// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import {CGBM} from "../../../src/core/standalone/basefns/CGBM.sol";
import {HALF_WAD, WAD} from "../../../src/libraries/Constants.sol";
import {Test} from "forge-std/Test.sol";

contract CGBMTest is Test {
    uint256 internal constant SIGMA_BASE = 0.1e18;
    uint256 internal constant SCALING_FACTOR = WAD;
    uint256 internal constant ALPHA = WAD / 2;
    uint256 internal constant INITIAL_SIGMA_RATIO = WAD;
    // floored sigma = SIGMA_BASE / sqrt(MIN_VARIANCE) = 0.1 / 0.01 = 10, within the safe per-report bound
    uint256 internal constant MIN_VARIANCE = 1e14;

    function _newBound(uint256 decay) internal returns (CGBM cgbm) {
        cgbm = new CGBM(SIGMA_BASE, SCALING_FACTOR, ALPHA, decay, INITIAL_SIGMA_RATIO, MIN_VARIANCE, address(this));
        cgbm.bind(address(this));
    }

    function test_Constructor_RevertsOnZeroMinVariance() public {
        vm.expectRevert(CGBM.InvalidMinVariance.selector);
        new CGBM(SIGMA_BASE, SCALING_FACTOR, ALPHA, 0.9e18, INITIAL_SIGMA_RATIO, 0, address(this));
    }

    /// @dev L-01: reject derived-value dust configs that would otherwise be degenerate.
    function test_Constructor_RevertsOnZeroDecay() public {
        vm.expectRevert(CGBM.InvalidDecay.selector);
        new CGBM(SIGMA_BASE, SCALING_FACTOR, ALPHA, 0, INITIAL_SIGMA_RATIO, MIN_VARIANCE, address(this));
    }

    function test_Constructor_RevertsOnDecayAboveWad() public {
        vm.expectRevert(CGBM.InvalidDecay.selector);
        new CGBM(SIGMA_BASE, SCALING_FACTOR, ALPHA, WAD + 1, INITIAL_SIGMA_RATIO, MIN_VARIANCE, address(this));
    }

    function test_Constructor_RevertsOnDustScaledSigmaBase() public {
        // sigmaBase * scalingFactor / WAD = 1 * 1 / 1e18 = 0
        vm.expectRevert(CGBM.InvalidScaledSigmaBase.selector);
        new CGBM(1, 1, ALPHA, 0.9e18, INITIAL_SIGMA_RATIO, MIN_VARIANCE, address(this));
    }

    function test_Constructor_RevertsOnDustInitialSigmaRatio() public {
        // initialSigmaRatio^2 / WAD = 1e8 * 1e8 / 1e18 = 0, so the variance prior fSqDown rounds to zero
        vm.expectRevert(CGBM.InvalidInitialSigmaRatio.selector);
        new CGBM(SIGMA_BASE, SCALING_FACTOR, ALPHA, 0.9e18, 1e8, MIN_VARIANCE, address(this));
    }

    /// @dev A zero exponent makes every non-neutral prediction a magnitude-one signal (binary-sign mode);
    ///      DGBM is the explicit binary base function, so CGBM rejects the configuration.
    function test_Constructor_RevertsOnZeroAlpha() public {
        vm.expectRevert(CGBM.InvalidAlpha.selector);
        new CGBM(SIGMA_BASE, SCALING_FACTOR, 0, 0.9e18, INITIAL_SIGMA_RATIO, MIN_VARIANCE, address(this));
    }

    /// @dev A dust minVariance lets the floored sigma exceed the transform-safe z domain: a single report
    ///      could produce a latent delta spanning the whole exponentiation range. (1e6 was this suite's own
    ///      previous constant: floored sigma = 0.1 / sqrt(1e-12) = 1e5 >> EXP_OVERFLOW.)
    function test_Constructor_RevertsOnMinVarianceTooSmall() public {
        vm.expectRevert(CGBM.InvalidMinVariance.selector);
        new CGBM(SIGMA_BASE, SCALING_FACTOR, ALPHA, 0.9e18, INITIAL_SIGMA_RATIO, 1e6, address(this));
    }

    /// @dev A huge minVariance rounds the floored sigma to zero, freezing every report.
    function test_Constructor_RevertsOnMinVarianceFreezingSigma() public {
        // scaledSigmaBase = 1e6; sqrtWad(1e31) ~ 3.16e24; divWad(1e6, 3.16e24) == 0
        vm.expectRevert(CGBM.InvalidMinVariance.selector);
        new CGBM(1e6, WAD, ALPHA, 0.9e18, INITIAL_SIGMA_RATIO, 1e31, address(this));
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
    ///      without the floor sigma's divWad reverts. The floor keeps the variance (and sigma) finite.
    function test_ZDelta_OneSidedStreak_NoRevert() public {
        CGBM cgbm = _newBound(0.5e18);
        int256 delta;
        for (uint256 i = 0; i < 100; i++) {
            delta = cgbm.zDelta(WAD);
        }
        assertGe(delta, 0);
    }
}
