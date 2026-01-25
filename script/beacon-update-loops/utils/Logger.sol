// SPDX-License-Identifier: MIT
pragma solidity 0.8.30;

import {console2} from "forge-std/console2.sol";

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

    /// @notice The number of updates written.
    uint256 public updateCount;

    /// @notice Writes beacon update data to the broadcast logs.
    /// @param update The beacon update data to write.
    function logUpdate(Update memory update) external {
        console2.log("Timestamp   :", update.timestamp);
        console2.log("Measurement : %18e", update.measurement);
        console2.log("Index       : %18e", update.index);
        console2.log("TwAvg Index : %18e", update.twAvgIndex);
        console2.log();

        updateCount++;
    }
}
