// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import {RelativeDominance} from "../../../src/core/group/groupfns/RelativeDominance.sol";
import {ICallerBound} from "../../../src/interfaces/ICallerBound.sol";
import {Test} from "forge-std/Test.sol";

/// @notice H-09: the dual-EMA observation must be the raw unconditional class score prediction[i+1],
/// NOT discounted again by (1 - prediction[0]).
contract RelativeDominanceTest is Test {
    uint256 internal constant ALPHA = 0.1e18;
    uint256 internal constant DECAY_FAST = 0.9e18;
    uint256 internal constant DECAY_SLOW = 0.99e18;

    function _zeros2() internal pure returns (uint256[] memory a) {
        a = new uint256[](2);
    }

    function _newBound() internal returns (RelativeDominance rd) {
        rd = new RelativeDominance(3, ALPHA, DECAY_FAST, DECAY_SLOW, _zeros2(), _zeros2(), address(this));
        rd.bind(address(this));
    }

    function _prediction() internal pure returns (uint256[] memory p) {
        // [irrelevant=0.8, A=0.14, B=0.06]
        p = new uint256[](3);
        (p[0], p[1], p[2]) = (0.8e18, 0.14e18, 0.06e18);
    }

    function test_Observation_IsUnconditional() public {
        RelativeDominance rd = _newBound();

        rd.zSpaceIndices(new int256[](2), _prediction());

        // initial fast/slow EMAs are 0, so each new EMA == observation == raw unconditional score
        assertEq(rd.mFast(0), 0.14e18, "mFast A must equal raw 0.14, not 0.14 * 0.2");
        assertEq(rd.mFast(1), 0.06e18, "mFast B must equal raw 0.06, not 0.06 * 0.2");
        assertEq(rd.mSlow(0), 0.14e18, "mSlow A must equal raw 0.14, not 0.14 * 0.2");
        assertEq(rd.mSlow(1), 0.06e18, "mSlow B must equal raw 0.06, not 0.06 * 0.2");
    }

    /// @dev A stationary class distribution (fast and slow EMAs encoding the same shape) carries no relative
    /// momentum, so every class must get an equal relative index. Starting both EMAs at their steady-state
    /// levels for a 0.14 / 0.06 stream, one update leaves them stationary. Pre-fix the same-absolute pseudocount
    /// distorted the fast/slow ratio per class and produced a spread (~3.26%).
    function test_StationaryDistribution_ProducesEqualIndices() public {
        // steady-state EMA levels: m = mean / (1 - decay); decayFast 0.9 -> /0.1, decaySlow 0.99 -> /0.01
        uint256[] memory initFast = new uint256[](2);
        (initFast[0], initFast[1]) = (1.4e18, 0.6e18);
        uint256[] memory initSlow = new uint256[](2);
        (initSlow[0], initSlow[1]) = (14e18, 6e18);

        RelativeDominance rd =
            new RelativeDominance(3, ALPHA, DECAY_FAST, DECAY_SLOW, initFast, initSlow, address(this));
        rd.bind(address(this));

        int256[] memory z = rd.zSpaceIndices(new int256[](2), _prediction());
        assertEq(z[0], z[1], "stationary distribution must produce equal relative indices");
    }

    /// @dev A finite slow horizon is required for the horizon normalization.
    function test_Constructor_RevertsOnDecaySlowEqualWad() public {
        vm.expectRevert(RelativeDominance.InvalidDecaySlow.selector);
        new RelativeDominance(3, ALPHA, DECAY_FAST, 1e18, _zeros2(), _zeros2(), address(this));
    }

    function test_ZSpaceIndices_RevertsWhenCallerUnauthorized() public {
        RelativeDominance rd =
            new RelativeDominance(3, ALPHA, DECAY_FAST, DECAY_SLOW, _zeros2(), _zeros2(), address(this));
        // not bound to this test contract

        vm.expectRevert(ICallerBound.UnauthorizedCaller.selector);
        rd.zSpaceIndices(new int256[](2), _prediction());
    }
}
