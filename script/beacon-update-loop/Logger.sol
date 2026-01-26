// SPDX-License-Identifier: MIT
pragma solidity 0.8.30;

/// @title Logger
/// @notice A contract to write beacon update data to broadcast logs.
contract Logger {
    /// @notice Writes a new beacon's initial state to the broadcast logs.
    /// @param beaconName The name of the beacon.
    /// @param initialTimestamp The timestamp of beacon creation.
    /// @param initialIndex The initial index at beacon creation. Scaled by 1e18.
    /// @param initialTwAvgIndex The initial time weighted average index value at beacon creation. Scaled by 1e18.
    function initializeBeacon(
        string memory beaconName,
        uint256 initialTimestamp,
        uint256 initialIndex,
        uint256 initialTwAvgIndex
    ) external pure {}

    /// @notice Writes beacon update data to the broadcast logs.
    /// @param beaconName The name of the beacon.
    /// @param timestamp The timestamp of the beacon update.
    /// @param measurement The measurement of the beacon update. Scaled by 1e18.
    /// @param index The index of the beacon update. Scaled by 1e18.
    /// @param twAvgIndex The time weighted average index of the beacon update. Scaled by 1e18.
    function logUpdate(
        string memory beaconName,
        uint256 timestamp,
        uint256 measurement,
        uint256 index,
        uint256 twAvgIndex
    ) external pure {}
}
