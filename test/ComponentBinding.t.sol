// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { Dominance } from "../src/core/group/groupfns/Dominance.sol";
import { RelativeDominance } from "../src/core/group/groupfns/RelativeDominance.sol";
import { CGBM } from "../src/core/standalone/basefns/CGBM.sol";
import { DGBM } from "../src/core/standalone/basefns/DGBM.sol";
import { ICallerBound } from "../src/interfaces/ICallerBound.sol";
import { Test } from "forge-std/Test.sol";

contract ComponentBindingTest is Test {
    uint256 internal constant _WAD = 1e18;

    function test_cgbm_Reverts_WhenCallerIsNotAuthorized(uint256 prediction) public {
        CGBM baseFn = new CGBM(0.1e18, _WAD, _WAD / 2, _WAD / 2, _WAD, 1e14, address(this));

        vm.expectRevert(ICallerBound.UnauthorizedCaller.selector);
        baseFn.zDelta(bound(prediction, 0, _WAD));
    }

    function test_dgbm_Reverts_WhenCallerIsNotAuthorized(bool positive) public {
        DGBM baseFn = new DGBM(0.1e18, _WAD, _WAD / 2, _WAD / 2, address(this));

        vm.expectRevert(ICallerBound.UnauthorizedCaller.selector);
        baseFn.zDelta(positive ? _WAD : 0);
    }

    function test_dominance_Reverts_WhenCallerIsNotAuthorized() public {
        Dominance groupFn = new Dominance(3, 0.1e18, _WAD / 2, _initialEma(), address(this));

        vm.expectRevert(ICallerBound.UnauthorizedCaller.selector);
        groupFn.zSpaceIndices(_oldZs(), _prediction());
    }

    function test_relativeDominance_Reverts_WhenCallerIsNotAuthorized() public {
        RelativeDominance groupFn =
            new RelativeDominance(3, 0.1e18, 0.4e18, 0.8e18, _initialEma(), _initialEma(), address(this));

        vm.expectRevert(ICallerBound.UnauthorizedCaller.selector);
        groupFn.zSpaceIndices(_oldZs(), _prediction());
    }

    function test_bindableComponents_CanBeBoundExactlyOnce() public {
        address caller = makeAddr("caller");

        CGBM cgbm = new CGBM(0.1e18, _WAD, _WAD / 2, _WAD / 2, _WAD, 1e14, address(this));
        cgbm.bind(caller);
        assertEq(cgbm.authorizedCaller(), caller);
        vm.expectRevert(ICallerBound.AlreadyBound.selector);
        cgbm.bind(address(this));

        DGBM dgbm = new DGBM(0.1e18, _WAD, _WAD / 2, _WAD / 2, address(this));
        dgbm.bind(caller);
        assertEq(dgbm.authorizedCaller(), caller);
        vm.expectRevert(ICallerBound.AlreadyBound.selector);
        dgbm.bind(address(this));

        Dominance dominance = new Dominance(3, 0.1e18, _WAD / 2, _initialEma(), address(this));
        dominance.bind(caller);
        assertEq(dominance.authorizedCaller(), caller);
        vm.expectRevert(ICallerBound.AlreadyBound.selector);
        dominance.bind(address(this));

        RelativeDominance relativeDominance =
            new RelativeDominance(3, 0.1e18, 0.4e18, 0.8e18, _initialEma(), _initialEma(), address(this));
        relativeDominance.bind(caller);
        assertEq(relativeDominance.authorizedCaller(), caller);
        vm.expectRevert(ICallerBound.AlreadyBound.selector);
        relativeDominance.bind(address(this));
    }

    function _initialEma() internal pure returns (uint256[] memory ema) {
        ema = new uint256[](2);
        ema[0] = _WAD;
        ema[1] = _WAD;
    }

    function _oldZs() internal pure returns (int256[] memory zs) {
        zs = new int256[](2);
    }

    function _prediction() internal pure returns (uint256[] memory prediction) {
        prediction = new uint256[](3);
        prediction[0] = 0.2e18;
        prediction[1] = 0.3e18;
        prediction[2] = 0.5e18;
    }
}
