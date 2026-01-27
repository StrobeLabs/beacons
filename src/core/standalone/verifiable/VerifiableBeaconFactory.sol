// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import {IBeacon} from "../../../interfaces/IBeacon.sol";
import {IBeaconFactory} from "../../../interfaces/IBeaconFactory.sol";
import {IIndexEngine} from "../../../interfaces/IIndexEngine.sol";
import {IVerifierAdapter} from "../../../interfaces/IVerifierAdapter.sol";
import {VerifiableBeacon} from "./VerifiableBeacon.sol";

/// @title VerifiableBeaconFactory
/// @notice A factory for creating VerifiableBeacon instances.
contract VerifiableBeaconFactory is IBeaconFactory {
    /// @notice Creates a beacon.
    /// @param owner The beacon's owner.
    /// @param adapter The beacon's verifier adapter.
    /// @param engine The beacon's index engine.
    /// @param initialIndex The beacon's initial index.
    /// @return beacon The newly created beacon.
    function createBeacon(address owner, IVerifierAdapter adapter, IIndexEngine engine, uint256 initialIndex)
        external
        returns (IBeacon beacon)
    {
        beacon = IBeacon(new VerifiableBeacon(owner, adapter, engine, initialIndex));
        emit BeaconCreated(beacon);
    }
}
