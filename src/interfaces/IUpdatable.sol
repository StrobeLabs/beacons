// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

/// @title IUpdatable
/// @notice Accepts an index update from an authorized caller without a proof.
interface IUpdatable {
    /// @notice Updates the beacon's index.
    /// @dev The beacon records the previous index for the elapsed interval and emits its index-update event.
    /// Each implementation determines who can call this function.
    /// @param index The new index value.
    function update(uint256 index) external;
}
