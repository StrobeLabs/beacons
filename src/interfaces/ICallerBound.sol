// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

/// @title ICallerBound
/// @notice Lets a designated binder choose the caller for a component once.
interface ICallerBound {
    /// @notice The caller lacks permission to update this component.
    error UnauthorizedCaller();

    /// @notice The component already has an authorized caller.
    error AlreadyBound();

    /// @notice The proposed caller is the zero address.
    error InvalidAuthorizedCaller();

    /// @notice Only the binder can call bind().
    error UnauthorizedBinder();

    /// @notice The constructor received the zero address as binder.
    error InvalidBinder();

    /// @notice Permanently authorizes one caller to update the component. Only the immutable binder may call this
    /// function, so a third party cannot claim an unbound component.
    /// @param caller The only address allowed to update the component.
    function bind(address caller) external;

    /// @notice Returns the address allowed to update the component.
    /// @return caller The authorized caller, or zero before binding.
    function authorizedCaller() external view returns (address caller);

    /// @notice Returns the address permitted to call bind().
    /// @return binder The binder address.
    function binder() external view returns (address binder);
}
