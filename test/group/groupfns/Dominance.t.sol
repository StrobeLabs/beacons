// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import {FixedPointMathLib} from "@solady/src/utils/FixedPointMathLib.sol";

import {Dominance} from "../../../src/core/group/groupfns/Dominance.sol";
import {ICallerBound} from "../../../src/interfaces/ICallerBound.sol";
import {WAD} from "../../../src/libraries/Constants.sol";
import {Test} from "forge-std/Test.sol";

/// @notice H-09: each relevant class score is already unconditional, so the observation must be the
/// raw prediction[i+1] -- NOT discounted again by (1 - prediction[0]).
contract DominanceTest is Test {
    uint256 internal constant ALPHA = 0.1e18;
    uint256 internal constant DECAY = 0.95e18;

    function _zeros2() internal pure returns (uint256[] memory a) {
        a = new uint256[](2);
    }

    function _newBound() internal returns (Dominance dom) {
        dom = new Dominance(3, ALPHA, DECAY, _zeros2(), address(this));
        dom.bind(address(this));
    }

    function _prediction() internal pure returns (uint256[] memory p) {
        // [irrelevant=0.8, A=0.14, B=0.06]
        p = new uint256[](3);
        (p[0], p[1], p[2]) = (0.8e18, 0.14e18, 0.06e18);
    }

    function test_Observation_IsUnconditional() public {
        Dominance dom = _newBound();

        int256[] memory result = dom.zSpaceIndices(new int256[](2), _prediction());

        // initial EMA is 0, so newEma == observation == raw unconditional class score
        assertEq(dom.ema(0), 0.14e18, "ema A must equal raw 0.14, not 0.14 * 0.2");
        assertEq(dom.ema(1), 0.06e18, "ema B must equal raw 0.06, not 0.06 * 0.2");

        // z = ln(newEma + ALPHA)
        assertEq(result[0], FixedPointMathLib.lnWad(int256(0.14e18 + ALPHA)));
        assertEq(result[1], FixedPointMathLib.lnWad(int256(0.06e18 + ALPHA)));
    }

    function test_ZSpaceIndices_RevertsWhenCallerUnauthorized() public {
        Dominance dom = new Dominance(3, ALPHA, DECAY, _zeros2(), address(this));
        // not bound to this test contract

        vm.expectRevert(ICallerBound.UnauthorizedCaller.selector);
        dom.zSpaceIndices(new int256[](2), _prediction());
    }
}
