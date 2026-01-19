// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import {IIndexComputer} from "./IIndexComputer.sol";
import {IVerifierAdapter} from "./IVerifierAdapter.sol";

/// @title IBeacon
/// @notice Interface that beacons implement.
interface IBeacon {
    /// @notice Event emitted when the beacon's index is updated.
    /// @param index The new value of the data stored.
    event IndexUpdated(uint256 index);

    /// @notice Thrown when a proof and inputs pair has already been used to update the index.
    error ProofAlreadyUsed();

    /// @notice Returns the beacon's current index value.
    /// @return index The current index value.
    function index() external view returns (uint256 index);

    /// @notice Updates the beacon's index value based on a proof and inputs pair.
    /// @param encodedProof The encoded proof of valid index update
    /// e.g. abi.encode(proof).
    /// @param encodedInputs The corresponding encoded inputs, usually containing data to help update the index
    /// e.g. abi.encode(inputs).
    function updateIndex(bytes calldata encodedProof, bytes calldata encodedInputs) external;

    /// @notice Returns the beacon's current verifier adapter.
    /// @return verifierAdapter The verifier adapter.
    function verifierAdapter() external view returns (IVerifierAdapter verifierAdapter);

    /// @notice Returns the beacon's current index computer.
    /// @return indexComputer The index computer.
    function indexComputer() external view returns (IIndexComputer indexComputer);

    /// @notice Sets the beacon's verifier adapter.
    /// @param newVerifierAdapter The new verifier adapter.
    function setVerifierAdapter(IVerifierAdapter newVerifierAdapter) external;

    /// @notice Sets the beacon's index computer.
    /// @param newIndexComputer The new index computer.
    function setIndexComputer(IIndexComputer newIndexComputer) external;
}
