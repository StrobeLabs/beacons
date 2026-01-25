// SPDX-License-Identifier: MIT
pragma solidity 0.8.30;

import {IBeacon} from "../interfaces/IBeacon.sol";
import {IBeaconFactory} from "../interfaces/IBeaconFactory.sol";
import {IIndexEngine} from "../interfaces/IIndexEngine.sol";
import {IVerifierAdapter} from "../interfaces/IVerifierAdapter.sol";
import {TwAvgBeacon} from "./TwAvgBeacon.sol";

/// @title TwAvgBeaconFactory
/// @notice A factory for creating TwAvgBeacon instances.
contract TwAvgBeaconFactory is IBeaconFactory {
    /// @inheritdoc IBeaconFactory
    function createBeacon(address owner, IVerifierAdapter adapter, IIndexEngine engine, uint256 initialIndex)
        external
        returns (IBeacon beacon)
    {
        beacon = new TwAvgBeacon(owner, adapter, engine, initialIndex);
        emit BeaconCreated(beacon);
    }
}
