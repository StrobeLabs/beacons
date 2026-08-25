// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import {IBeacon} from "./interfaces/IBeacon.sol";
import {IBeaconRegistry} from "./interfaces/IBeaconRegistry.sol";
import {Ownable} from "@solady/src/auth/Ownable.sol";

/// @title BeaconRegistry
/// @notice A registry for beacons
/// @dev CONFIGURATION SAFETY: constructors and factories enforce only local type/nonzero checks, not a full
///      economically-safe parameter envelope, so the registrar must independently vet a beacon's config.
contract BeaconRegistry is IBeaconRegistry, Ownable {
    /// @notice A mapping of beacon addresses to their registration status
    mapping(IBeacon beacon => bool registered) public beacons;

    constructor(address owner) {
        _initializeOwner(owner);
    }

    /// @inheritdoc IBeaconRegistry
    function registerBeacon(IBeacon beacon) external onlyOwner {
        beacons[beacon] = true;
        emit BeaconRegistered(beacon, beacon.indexWithoutTimestamp());
    }

    /// @inheritdoc IBeaconRegistry
    /// @dev The `indexWithoutTimestamp()` call is only for event metadata and must never block
    ///      de-registration: a hostile or broken beacon whose read reverts would otherwise roll back
    ///      the whole call and keep itself registered forever. Read it defensively and fall back to 0
    ///      when it reverts.
    function unregisterBeacon(IBeacon beacon) external onlyOwner {
        beacons[beacon] = false;

        uint256 lastIndex;
        try beacon.indexWithoutTimestamp() returns (uint256 idx) {
            lastIndex = idx;
        } catch {}

        emit BeaconUnregistered(beacon, lastIndex);
    }

    /// @inheritdoc IBeaconRegistry
    function isBeaconRegistered(IBeacon beacon) external view returns (bool isRegistered) {
        return beacons[beacon];
    }
}
