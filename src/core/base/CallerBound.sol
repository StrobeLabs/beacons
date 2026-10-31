// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { ICallerBound } from "../../interfaces/ICallerBound.sol";

/// @title CallerBound
/// @notice Shared binding logic for mutable implementation components that must only be called by a parent core.
abstract contract CallerBound is ICallerBound {
    /// @inheritdoc ICallerBound
    /// @dev The only address permitted to call bind(): the deployer, or a factory that creates and
    /// binds the component within the same transaction. Gating bind() on msg.sender (not
    /// tx.origin) stops a phished deployer transaction from letting an intermediary contract bind
    /// the component to an attacker, and stops a third party from front-running the binding.
    address public immutable override binder;

    /// @inheritdoc ICallerBound
    address public override authorizedCaller;

    /*//////////////////////////////////////////////////////////////////////////
                                   CONSTRUCTOR
    //////////////////////////////////////////////////////////////////////////*/

    /// @notice Initializes CallerBound configuration.
    /// @param binder_ The address permitted to bind this component to its parent.
    constructor(address binder_) {
        require(binder_ != address(0), InvalidBinder());
        binder = binder_;
    }

    /*//////////////////////////////////////////////////////////////////////////
                                     BINDING
    //////////////////////////////////////////////////////////////////////////*/

    /// @inheritdoc ICallerBound
    function bind(address caller) external override {
        require(msg.sender == binder, UnauthorizedBinder());
        require(caller != address(0), InvalidAuthorizedCaller());
        require(authorizedCaller == address(0), AlreadyBound());
        authorizedCaller = caller;
    }

    /// @dev Reverts unless the caller has been bound to this component.
    function _checkAuthorizedCaller() internal view {
        require(msg.sender == authorizedCaller, UnauthorizedCaller());
    }
}
