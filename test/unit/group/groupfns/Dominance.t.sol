// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { FixedPointMathLib } from "solady/src/utils/FixedPointMathLib.sol";

import { Dominance } from "src/core/group/groupfns/Dominance.sol";
import { ICallerBound } from "src/interfaces/ICallerBound.sol";
import { BaseTest } from "../../../utils/BaseTest.sol";

/// @notice Each relevant class adds its unconditional prediction score to its accumulator.
contract DominanceTest is BaseTest {
    uint256 internal constant _ALPHA = 0.1e18;
    uint256 internal constant _DECAY = 0.95e18;

    function _newBound() internal returns (Dominance dom) {
        dom = new Dominance(3, _ALPHA, _DECAY, new uint256[](2), address(this));
        dom.bind(address(this));
    }

    function test_Observation_IsUnconditional() public {
        Dominance dom = _newBound();

        int256[] memory result = dom.zSpaceIndices(new int256[](2), toArray(0.8e18, 0.14e18, 0.06e18));

        // The accumulator starts at zero, so its first value equals the class score.
        assertEq(dom.ema(0), 0.14e18, "ema A must equal raw 0.14, not 0.14 * 0.2");
        assertEq(dom.ema(1), 0.06e18, "ema B must equal raw 0.06, not 0.06 * 0.2");

        // z = ln(newEma + _ALPHA)
        assertEq(result[0], FixedPointMathLib.lnWad(int256(0.14e18 + _ALPHA)));
        assertEq(result[1], FixedPointMathLib.lnWad(int256(0.06e18 + _ALPHA)));
    }

    function test_ZSpaceIndices_RevertsWhenCallerUnauthorized() public {
        Dominance dom = new Dominance(3, _ALPHA, _DECAY, new uint256[](2), address(this));

        vm.expectRevert(ICallerBound.UnauthorizedCaller.selector);
        dom.zSpaceIndices(new int256[](2), toArray(0.8e18, 0.14e18, 0.06e18));
    }
}
