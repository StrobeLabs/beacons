// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

/// @title IUpdatable
/// @notice Interface for beacons whose index can be updated without a proof.
interface IUpdatable {
    /// @notice Updates the beacon's index.
    /// @dev Emits the beacon's index-update event after recording the previous index over the elapsed interval.
    /// The implementation determines which caller is authorized to update it.
    /// @param index The new index value.
    function update(uint256 index) external;
}
