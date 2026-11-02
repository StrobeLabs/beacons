// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { IBeacon } from "./IBeacon.sol";

/// @title IBeaconRegistry
/// @notice Lists beacons that the registry owner recommends.
interface IBeaconRegistry {
    /// @notice The owner registered a beacon.
    /// @param beacon The registered beacon.
    /// @param index The beacon index at registration.
    event BeaconRegistered(IBeacon beacon, uint256 index);

    /// @notice The owner removed a beacon.
    /// @param beacon The unregistered beacon.
    /// @param index The beacon index at removal, or zero if the index call reverts.
    event BeaconUnregistered(IBeacon beacon, uint256 index);

    /// @notice Returns whether the registry lists the beacon.
    /// @param beacon The beacon address.
    /// @return Whether the beacon is registered.
    function beacons(IBeacon beacon) external view returns (bool);

    /// @notice Adds a beacon to the recommendation list.
    /// @dev Only the owner can register a beacon. Registration reads its index and emits {BeaconRegistered}.
    /// @param beacon The beacon to register.
    function registerBeacon(IBeacon beacon) external;

    /// @notice Removes a beacon from the recommendation list without changing existing consumers.
    /// @dev Only the owner can remove a beacon. Removal emits {BeaconUnregistered} even if the index call reverts.
    /// @param beacon The beacon to unregister.
    function unregisterBeacon(IBeacon beacon) external;

    /// @notice Checks if a beacon is registered.
    /// @param beacon The beacon to check.
    /// @return isRegistered Whether the beacon is registered.
    function isBeaconRegistered(IBeacon beacon) external view returns (bool);
}
