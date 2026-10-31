// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { Ownable } from "solady/src/auth/Ownable.sol";

import { IBeacon } from "./interfaces/IBeacon.sol";
import { IBeaconRegistry } from "./interfaces/IBeaconRegistry.sol";

/// @title BeaconRegistry
/// @notice See the documentation in {IBeaconRegistry}.
/// @dev CONFIGURATION SAFETY: constructors and factories enforce only local type/nonzero checks, not a full
/// economically-safe parameter envelope, so the registrar must independently vet a beacon's config.
contract BeaconRegistry is IBeaconRegistry, Ownable {
    /// @inheritdoc IBeaconRegistry
    mapping(IBeacon beacon => bool registered) public override beacons;

    /*//////////////////////////////////////////////////////////////////////////
                                   CONSTRUCTOR
    //////////////////////////////////////////////////////////////////////////*/

    /// @notice Initializes BeaconRegistry configuration.
    /// @param owner The initial owner allowed to register and unregister beacons.
    constructor(address owner) {
        _initializeOwner(owner);
    }

    /*//////////////////////////////////////////////////////////////////////////
                                   REGISTRATION
    //////////////////////////////////////////////////////////////////////////*/

    /// @inheritdoc IBeaconRegistry
    function registerBeacon(IBeacon beacon) external override onlyOwner {
        beacons[beacon] = true;
        (uint256 index,) = beacon.index();
        emit BeaconRegistered(beacon, index);
    }

    /// @inheritdoc IBeaconRegistry
    /// @dev The `index()` call is only for event metadata and must never block de-registration: a hostile or
    /// broken beacon whose read reverts would otherwise roll back the whole call and keep itself registered
    /// forever. Read it defensively and fall back to 0 when it reverts.
    function unregisterBeacon(IBeacon beacon) external override onlyOwner {
        beacons[beacon] = false;

        uint256 lastIndex;
        try beacon.index() returns (uint256 idx, uint256) {
            lastIndex = idx;
        } catch { }

        emit BeaconUnregistered(beacon, lastIndex);
    }

    /// @inheritdoc IBeaconRegistry
    function isBeaconRegistered(IBeacon beacon) external view override returns (bool isRegistered) {
        return beacons[beacon];
    }
}
