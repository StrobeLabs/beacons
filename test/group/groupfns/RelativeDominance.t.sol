// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { FixedPointMathLib } from "solady/src/utils/FixedPointMathLib.sol";

import { RelativeDominance } from "../../../src/core/group/groupfns/RelativeDominance.sol";
import { ICallerBound } from "../../../src/interfaces/ICallerBound.sol";
import { WAD } from "../../../src/libraries/Constants.sol";
import { Test } from "forge-std/Test.sol";

/// @notice Both accumulators use each relevant class's unconditional prediction score.
contract RelativeDominanceTest is Test {
    using FixedPointMathLib for uint256;

    uint256 internal constant _ALPHA = 0.1e18;
    uint256 internal constant _DECAY_FAST = 0.9e18;
    uint256 internal constant _DECAY_SLOW = 0.99e18;

    function _zeros2() internal pure returns (uint256[] memory a) {
        a = new uint256[](2);
    }

    function _newBound() internal returns (RelativeDominance rd) {
        rd = new RelativeDominance(3, _ALPHA, _DECAY_FAST, _DECAY_SLOW, _zeros2(), _zeros2(), address(this));
        rd.bind(address(this));
    }

    function _prediction() internal pure returns (uint256[] memory p) {
        p = new uint256[](3);
        (p[0], p[1], p[2]) = (0.8e18, 0.14e18, 0.06e18);
    }

    function test_Observation_IsUnconditional() public {
        RelativeDominance rd = _newBound();

        rd.zSpaceIndices(new int256[](2), _prediction());

        // Both accumulators start at zero, so their first values equal the class scores.
        assertEq(rd.mFast(0), 0.14e18, "mFast A must equal raw 0.14, not 0.14 * 0.2");
        assertEq(rd.mFast(1), 0.06e18, "mFast B must equal raw 0.06, not 0.06 * 0.2");
        assertEq(rd.mSlow(0), 0.14e18, "mSlow A must equal raw 0.14, not 0.14 * 0.2");
        assertEq(rd.mSlow(1), 0.06e18, "mSlow B must equal raw 0.06, not 0.06 * 0.2");
    }

    /// @dev Class scores of 0.14 and 0.06 give equal relative indices when both accumulators start at steady state.
    function test_StationaryDistribution_ProducesEqualIndices() public {
        // The steady-state accumulator is mean / (1 - decay). The two horizons here are 10 and 100 reports.
        uint256[] memory initFast = new uint256[](2);
        (initFast[0], initFast[1]) = (1.4e18, 0.6e18);
        uint256[] memory initSlow = new uint256[](2);
        (initSlow[0], initSlow[1]) = (14e18, 6e18);

        RelativeDominance rd =
            new RelativeDominance(3, _ALPHA, _DECAY_FAST, _DECAY_SLOW, initFast, initSlow, address(this));
        rd.bind(address(this));

        int256[] memory z = rd.zSpaceIndices(new int256[](2), _prediction());
        assertEq(z[0], z[1], "stationary distribution must produce equal relative indices");
    }

    /// @dev Start both accumulators at steady state for the sampled means and decay rates. The 1e9 z-space
    /// tolerance allows for rounding when computing the initial state and normalizing it.
    function testFuzz_StationaryDistribution_ProducesEqualIndices(
        uint256 muA,
        uint256 muB,
        uint256 decayFast,
        uint256 decaySlow,
        uint256 alpha
    )
        public
    {
        muA = bound(muA, 0.01e18, 1e18);
        muB = bound(muB, 0.01e18, 1e18);
        decayFast = bound(decayFast, 0.5e18, 0.95e18);
        decaySlow = bound(decaySlow, decayFast + 0.01e18, 0.999e18);
        alpha = bound(alpha, 0.001e18, 1e18);

        uint256[] memory initFast = new uint256[](2);
        initFast[0] = muA.divWad(WAD - decayFast);
        initFast[1] = muB.divWad(WAD - decayFast);
        uint256[] memory initSlow = new uint256[](2);
        initSlow[0] = muA.divWad(WAD - decaySlow);
        initSlow[1] = muB.divWad(WAD - decaySlow);

        RelativeDominance rd = new RelativeDominance(3, alpha, decayFast, decaySlow, initFast, initSlow, address(this));
        rd.bind(address(this));

        uint256[] memory p = new uint256[](3);
        (p[0], p[1], p[2]) = (0, muA, muB);

        int256[] memory z = rd.zSpaceIndices(new int256[](2), p);
        assertApproxEqAbs(z[0], z[1], 1e9, "stationary distribution must produce equal relative indices");
    }

    /// @dev With slow decay equal to one, a constant nonzero score has no finite steady-state accumulator.
    function test_Constructor_RevertsOnDecaySlowEqualWad() public {
        vm.expectRevert(RelativeDominance.InvalidDecaySlow.selector);
        new RelativeDominance(3, _ALPHA, _DECAY_FAST, 1e18, _zeros2(), _zeros2(), address(this));
    }

    function test_ZSpaceIndices_RevertsWhenCallerUnauthorized() public {
        RelativeDominance rd =
            new RelativeDominance(3, _ALPHA, _DECAY_FAST, _DECAY_SLOW, _zeros2(), _zeros2(), address(this));

        vm.expectRevert(ICallerBound.UnauthorizedCaller.selector);
        rd.zSpaceIndices(new int256[](2), _prediction());
    }
}
