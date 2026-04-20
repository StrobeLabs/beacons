// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import {ICallerBound} from "../../interfaces/ICallerBound.sol";

/// @title CallerBound
/// @notice Shared binding logic for mutable implementation components that must only be called by a parent core.
abstract contract CallerBound is ICallerBound {
    address public authorizedCaller;

    /// @inheritdoc ICallerBound
    function bind(address caller) external {
        if (caller == address(0)) revert InvalidAuthorizedCaller();
        if (authorizedCaller != address(0)) revert AlreadyBound();
        authorizedCaller = caller;
    }

    /// @dev Reverts unless the caller has been bound to this component.
    function _checkAuthorizedCaller() internal view {
        if (msg.sender != authorizedCaller) revert UnauthorizedCaller();
    }
}
