// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { Test } from "forge-std/Test.sol";

import { CGBM } from "src/core/standalone/basefns/CGBM.sol";
import { DGBM } from "src/core/standalone/basefns/DGBM.sol";
import { ICallerBound } from "src/interfaces/ICallerBound.sol";
import { WAD as _WAD } from "src/libraries/Constants.sol";

contract ComponentBindingFuzzTest is Test {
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
}
