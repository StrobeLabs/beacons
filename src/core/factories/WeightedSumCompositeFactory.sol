// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { IBeacon } from "../../interfaces/IBeacon.sol";

import { CompositeBeacon } from "../composite/CompositeBeacon.sol";
import { WeightedSum } from "../composite/composers/WeightedSum.sol";

/// @title WeightedSumCompositeFactory
/// @notice A factory for creating CompositeBeacon instances with a WeightedSum composer.
contract WeightedSumCompositeFactory {
    /// @notice Creates a new CompositeBeacon with a WeightedSum composer.
    /// @param referenceBeacons The reference beacons to compose.
    /// @param weights The weights for the WeightedSum composer.
    /// @param keeper The address authorized to call update() on the beacon.
    /// @return beacon The newly created CompositeBeacon instance.
    function createBeacon(
        IBeacon[] memory referenceBeacons,
        uint256[] memory weights,
        address keeper
    )
        external
        returns (CompositeBeacon)
    {
        WeightedSum weightedSum = new WeightedSum(weights);
        return new CompositeBeacon(referenceBeacons, weightedSum, keeper);
    }
}
