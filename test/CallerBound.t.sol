// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { CallerBound } from "../src/core/base/CallerBound.sol";
import { ICallerBound } from "../src/interfaces/ICallerBound.sol";
import { Test } from "forge-std/Test.sol";

contract CallerBoundTest is Test {
    address internal binder = makeAddr("binder");
    address internal attacker = makeAddr("attacker");
    address internal parent = makeAddr("parent");

    function test_Constructor_RevertsOnZeroBinder() public {
        vm.expectRevert(ICallerBound.InvalidBinder.selector);
        new MockCallerBound(address(0));
    }

    function test_Binder_IsRecordedAtConstruction() public {
        MockCallerBound m = new MockCallerBound(binder);
        assertEq(m.binder(), binder);
    }

    function test_Bind_SucceedsForBinder() public {
        MockCallerBound m = new MockCallerBound(binder);

        vm.prank(binder);
        m.bind(parent);

        assertEq(m.authorizedCaller(), parent);
    }

    function test_Bind_RevertsForNonBinder() public {
        MockCallerBound m = new MockCallerBound(binder);

        vm.prank(attacker, attacker);
        vm.expectRevert(ICallerBound.UnauthorizedBinder.selector);
        m.bind(attacker);
    }

    function test_Bind_RevertsForIntermediaryEvenWhenBinderIsTxOrigin() public {
        MockCallerBound m = new MockCallerBound(binder);
        BindIntermediary intermediary = new BindIntermediary();

        // The binder starts the transaction, but the intermediary calls bind().
        vm.prank(binder, binder);
        vm.expectRevert(ICallerBound.UnauthorizedBinder.selector);
        intermediary.attemptBind(m, attacker);
    }

    function test_Bind_RevertsOnZeroCaller() public {
        MockCallerBound m = new MockCallerBound(binder);

        vm.prank(binder);
        vm.expectRevert(ICallerBound.InvalidAuthorizedCaller.selector);
        m.bind(address(0));
    }

    function test_Bind_RevertsWhenAlreadyBound() public {
        MockCallerBound m = new MockCallerBound(binder);

        vm.prank(binder);
        m.bind(parent);

        vm.prank(binder);
        vm.expectRevert(ICallerBound.AlreadyBound.selector);
        m.bind(attacker);
    }

    function test_ProtectedCall_OnlyAuthorizedCaller() public {
        MockCallerBound m = new MockCallerBound(binder);

        vm.prank(binder);
        m.bind(parent);

        vm.prank(attacker);
        vm.expectRevert(ICallerBound.UnauthorizedCaller.selector);
        m.protectedCall();

        vm.prank(parent);
        m.protectedCall();
    }
}

contract MockCallerBound is CallerBound {
    constructor(address binder_) CallerBound(binder_) { }

    function protectedCall() external view {
        _checkAuthorizedCaller();
    }
}

contract BindIntermediary {
    function attemptBind(ICallerBound component, address caller) external {
        component.bind(caller);
    }
}
