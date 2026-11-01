// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { ICallerBound } from "../../interfaces/ICallerBound.sol";

/// @title CallerBound
/// @notice Restricts a component's protected calls to one parent contract.
abstract contract CallerBound is ICallerBound {
    /// @inheritdoc ICallerBound
    /// @dev Only this address can bind the parent. Set it to the deployer or the factory that will call bind().
    /// Other accounts cannot bind first. A contract called by the binder cannot bind on its behalf.
    address public immutable override binder;

    /// @inheritdoc ICallerBound
    address public override authorizedCaller;

    /*//////////////////////////////////////////////////////////////////////////
                                   CONSTRUCTOR
    //////////////////////////////////////////////////////////////////////////*/

    /// @notice Sets the address that can bind the parent.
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

    /// @dev Reverts unless the bound address made this call.
    function _checkAuthorizedCaller() internal view {
        require(msg.sender == authorizedCaller, UnauthorizedCaller());
    }
}
