// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { IBeacon } from "../../interfaces/IBeacon.sol";
import { IComposer } from "../../interfaces/IComposer.sol";

import { CompositeBeacon } from "./CompositeBeacon.sol";

/// @title CompositeBeaconFactory
/// @notice A factory for creating CompositeBeacon instances with generic components.
contract CompositeBeaconFactory {
    /// @notice Creates a new CompositeBeacon.
    /// @param referenceBeacons The reference beacons to compose.
    /// @param composer The composer instance.
    /// @param keeper The address authorized to call update() on the beacon.
    /// @return beacon The newly created CompositeBeacon instance.
    function createBeacon(
        IBeacon[] memory referenceBeacons,
        IComposer composer,
        address keeper
    )
        external
        returns (CompositeBeacon)
    {
        return new CompositeBeacon(referenceBeacons, composer, keeper);
    }
}
