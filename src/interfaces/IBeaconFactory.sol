// SPDX-License-Identifier: MIT
pragma solidity 0.8.30;

import {IBeacon} from "./IBeacon.sol";

/// @title IBeaconFactory
/// @notice Interface for beacon factories.
interface IBeaconFactory {
    /// @notice Event emitted when a beacon is created.
    /// @param beacon The created beacon.
    event BeaconCreated(IBeacon beacon);
}
