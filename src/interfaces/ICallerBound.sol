// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

/// @title ICallerBound
/// @notice Interface for mutable implementation components that must be bound to exactly one caller.
interface ICallerBound {
    /// @notice Thrown when a mutating function is called by an account other than the authorized caller.
    error UnauthorizedCaller();

    /// @notice Thrown when attempting to bind a component that has already been bound.
    error AlreadyBound();

    /// @notice Thrown when attempting to bind a component to the zero address.
    error InvalidAuthorizedCaller();

    /// @notice Thrown when bind() is called by an account other than the binder.
    error UnauthorizedBinder();

    /// @notice Thrown when the binder is the zero address at construction.
    error InvalidBinder();

    /// @notice Binds the component to exactly one caller. Only callable by the immutable binder, which
    ///         prevents a third party from front-running the binding of a not-yet-composed component.
    /// @param caller The only address allowed to invoke mutating entrypoints.
    function bind(address caller) external;

    /// @notice Returns the address allowed to invoke mutating entrypoints.
    /// @return caller The authorized caller.
    function authorizedCaller() external view returns (address caller);

    /// @notice Returns the address permitted to call bind().
    /// @return binder The binder address.
    function binder() external view returns (address binder);
}
