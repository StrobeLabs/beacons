// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { Ownable } from "solady/src/auth/Ownable.sol";

import { IBeacon } from "./interfaces/IBeacon.sol";
import { IBeaconRegistry } from "./interfaces/IBeaconRegistry.sol";

/// @title BeaconRegistry
/// @notice Lists the beacons the owner recommends.
/// @dev The owner must review each beacon's economic parameters before listing it. Individual component checks
/// do not establish that the combined configuration is safe.
contract BeaconRegistry is IBeaconRegistry, Ownable {
    /// @inheritdoc IBeaconRegistry
    mapping(IBeacon beacon => bool registered) public override beacons;

    /*//////////////////////////////////////////////////////////////////////////
                                   CONSTRUCTOR
    //////////////////////////////////////////////////////////////////////////*/

    /// @notice Sets the registry's initial owner.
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
    /// @dev If the beacon reverts on the index read, emit zero as the index and complete the removal.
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
