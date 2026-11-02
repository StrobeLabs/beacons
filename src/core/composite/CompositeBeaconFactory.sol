// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { IBeacon } from "../../interfaces/IBeacon.sol";
import { IComposer } from "../../interfaces/IComposer.sol";

import { CompositeBeacon } from "./CompositeBeacon.sol";

/// @title CompositeBeaconFactory
/// @notice Deploys CompositeBeacon contracts.
contract CompositeBeaconFactory {
    /// @notice Deploys a CompositeBeacon.
    /// @param referenceBeacons The reference beacons to compose.
    /// @param composer The composer that combines the reference indices.
    /// @param keeper The address authorized to call update() on the beacon.
    /// @return beacon The deployed CompositeBeacon.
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
