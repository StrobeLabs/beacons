// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import {ICallerBound} from "../interfaces/ICallerBound.sol";

/// @title BindingLib
/// @notice Helper functions for atomically binding mutable child components during parent construction.
library BindingLib {
    /// @notice Thrown when a bindable component is already bound to a different caller.
    error InvalidComponentBinding(address component, address authorizedCaller, address expectedCaller);

    /// @dev Binds `component` to the calling contract iff it implements `ICallerBound` and is currently unbound.
    ///      Reverts if the component is already bound to a different caller. No-ops for components that do not
    ///      implement `authorizedCaller()`.
    function bindComponent(address component) internal {
        (bool ok, bytes memory data) =
            component.staticcall(abi.encodeCall(ICallerBound.authorizedCaller, ()));
        if (!ok || data.length != 32) return;

        address currentCaller = abi.decode(data, (address));
        address expectedCaller = address(this);
        if (currentCaller == address(0)) {
            ICallerBound(component).bind(expectedCaller);
            return;
        }

        if (currentCaller != expectedCaller) {
            revert InvalidComponentBinding(component, currentCaller, expectedCaller);
        }
    }
}
