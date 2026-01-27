// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import {IBeacon} from "../../../interfaces/IBeacon.sol";
import {IBeaconFactory} from "../../../interfaces/IBeaconFactory.sol";
import {IIndexComposer} from "../../../interfaces/IIndexComposer.sol";
import {CompositeBeacon} from "./CompositeBeacon.sol";

/// @title CompositeBeaconFactory
/// @notice A factory for creating CompositeBeacon instances.
contract CompositeBeaconFactory is IBeaconFactory {
    /// @notice Creates a composite beacon.
    /// @param owner The beacon's owner.
    /// @param components The initial component beacons.
    /// @param composer The beacon's index composer.
    /// @return beacon The newly created beacon.
    function createBeacon(address owner, IBeacon[] memory components, IIndexComposer composer)
        external
        returns (IBeacon beacon)
    {
        beacon = IBeacon(new CompositeBeacon(owner, components, composer));
        emit BeaconCreated(beacon);
    }
}
