// SPDX-License-Identifier: MIT
pragma solidity 0.8.30;

import {IBeacon} from "./IBeacon.sol";
import {IIndexEngine} from "./IIndexEngine.sol";
import {IVerifierAdapter} from "./IVerifierAdapter.sol";

/// @title IBeaconFactory
/// @notice Interface for beacon factories.
interface IBeaconFactory {
    /// @notice Event emitted when a beacon is created.
    /// @param beacon The created beacon.
    event BeaconCreated(IBeacon beacon);

    /// @notice Creates a beacon.
    /// @param owner The beacon's owner.
    /// @param adapter The beacon's verifier adapter.
    /// @param engine The beacon's index engine.
    /// @param initialIndex The beacon's initial index.
    /// @return beacon The newly created beacon.
    function createBeacon(address owner, IVerifierAdapter adapter, IIndexEngine engine, uint256 initialIndex)
        external
        returns (IBeacon beacon);
}
