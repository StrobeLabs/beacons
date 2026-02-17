// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import {IBeacon} from "./IBeacon.sol";

/// @title IBeaconRegistry
/// @notice Interface for the BeaconRegistry.
interface IBeaconRegistry {
    /// @notice Emitted when a beacon is registered.
    /// @param beacon The registered beacon.
    /// @param index The index of the beacon at the time of registration.
    event BeaconRegistered(IBeacon beacon, uint256 index);

    /// @notice Emitted when a beacon is unregistered.
    /// @param beacon The unregistered beacon.
    /// @param index The index of the beacon at the time of unregistration.
    event BeaconUnregistered(IBeacon beacon, uint256 index);

    /// @notice Registers a beacon.
    /// @param beacon The beacon to register.
    function registerBeacon(IBeacon beacon) external;

    /// @notice Unregisters a beacon.
    /// @param beacon The beacon to unregister.
    function unregisterBeacon(IBeacon beacon) external;

    /// @notice Checks if a beacon is registered.
    /// @param beacon The beacon to check.
    /// @return isRegistered Whether the beacon is registered.
    function isBeaconRegistered(IBeacon beacon) external view returns (bool);
}
