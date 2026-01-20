// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import {IIndexEngine} from "./IIndexEngine.sol";
import {IVerifierAdapter} from "./IVerifierAdapter.sol";

/// @title IBeacon
/// @notice Interface that beacons implement.
interface IBeacon {
    /// @notice Event emitted when the beacon's index is updated.
    /// @param index The new value of the data stored.
    event IndexUpdated(uint256 index);

    /// @notice Returns the beacon's current index value.
    /// @return index The current index value.
    function index() external view returns (uint256 index);

    /// @notice Updates the beacon's index value based on a proof and inputs pair.
    /// @param proof The proof of valid index update
    /// @param inputs The corresponding inputs, usually containing data to help update the index
    /// @dev The format to pass proof and inputs is determined by the verifier adapter.
    function updateIndex(bytes calldata proof, bytes calldata inputs) external;

    /// @notice Returns the beacon's current verifier adapter.
    /// @return verifierAdapter The verifier adapter.
    function verifierAdapter() external view returns (IVerifierAdapter verifierAdapter);

    /// @notice Returns the beacon's current index engine.
    /// @return indexEngine The index engine.
    function indexEngine() external view returns (IIndexEngine indexEngine);

    /// @notice Sets the beacon's verifier adapter.
    /// @param newVerifierAdapter The new verifier adapter.
    function setVerifierAdapter(IVerifierAdapter newVerifierAdapter) external;

    /// @notice Sets the beacon's index engine.
    /// @param newIndexEngine The new index engine.
    function setIndexEngine(IIndexEngine newIndexEngine) external;
}
