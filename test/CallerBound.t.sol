// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { CallerBound } from "../src/core/base/CallerBound.sol";
import { ICallerBound } from "../src/interfaces/ICallerBound.sol";
import { Test } from "forge-std/Test.sol";

/// @notice M04: bind() is restricted to the immutable binder by msg.sender. Unlike a tx.origin gate,
/// this rejects an intermediary contract even when the binder originated the transaction, so a phished
/// deployer transaction cannot let a third party bind a not-yet-composed component to an attacker.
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

    /// @dev The core of the fix: an intermediary contract cannot bind even when the call originates
    /// from the binder's transaction (tx.origin == binder). A tx.origin gate would have allowed this.
    function test_Bind_RevertsForIntermediaryEvenWhenBinderIsTxOrigin() public {
        MockCallerBound m = new MockCallerBound(binder);
        BindIntermediary intermediary = new BindIntermediary();

        // msg.sender AND tx.origin are the binder for the call into the intermediary; inside it, the
        // call to bind() has msg.sender == intermediary != binder, so it is rejected.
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
        m.protectedCall(); // authorized caller succeeds
    }
}

/// @dev Minimal concrete CallerBound to exercise the base directly, decoupled from any component.
contract MockCallerBound is CallerBound {
    constructor(address binder_) CallerBound(binder_) { }

    function protectedCall() external view {
        _checkAuthorizedCaller();
    }
}

/// @dev Calls bind() so the component sees msg.sender == this contract, modelling a phished deployer
/// routing through a malicious intermediary.
contract BindIntermediary {
    function attemptBind(ICallerBound component, address caller) external {
        component.bind(caller);
    }
}
