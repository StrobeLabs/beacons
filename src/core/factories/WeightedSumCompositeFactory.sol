// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { IBeacon } from "../../interfaces/IBeacon.sol";

import { CompositeBeacon } from "../composite/CompositeBeacon.sol";
import { WeightedSum } from "../composite/composers/WeightedSum.sol";

/// @title WeightedSumCompositeFactory
/// @notice Deploys composite beacons that use a WeightedSum composer.
contract WeightedSumCompositeFactory {
    /// @notice Deploys the composer and the beacon that reads it.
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
