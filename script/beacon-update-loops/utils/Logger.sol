// SPDX-License-Identifier: MIT
pragma solidity 0.8.30;

/// @title Logger
/// @notice A contract to write beacon update data to broadcast logs.
contract Logger {
    /// @notice The beacon update data struct.
    /// @param timestamp The timestamp of the beacon update.
    /// @param measurement The measurement of the beacon update. Scaled by 1e18.
    /// @param index The index of the beacon update. Scaled by 1e18.
    /// @param twAvgIndex The time weighted average index of the beacon update. Scaled by 1e18.
    struct Update {
        uint256 timestamp;
        uint256 measurement;
        uint256 index;
        uint256 twAvgIndex;
    }

    /// @notice The last beacon update data written.
    Update public lastUpdate;

    /// @notice Writes the initial beacon data (before any updates) to the broadcast logs.
    /// @param initialTimestamp The timestamp of beacon creation.
    /// @param initialIndex The initial index at beacon creation. Scaled by 1e18.
    /// @param initialTwAvgIndex The initial time weighted average index value at beacon creation. Scaled by 1e18.
    constructor(uint256 initialTimestamp, uint256 initialIndex, uint256 initialTwAvgIndex) {
        lastUpdate = Update(initialTimestamp, 0, initialIndex, initialTwAvgIndex);
    }

    /// @notice Writes beacon update data to the broadcast logs.
    /// @param update The beacon update data to write.
    function logUpdate(Update memory update) external {
        lastUpdate = update;
    }
}
