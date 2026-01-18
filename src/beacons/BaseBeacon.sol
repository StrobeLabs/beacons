// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import {IBeacon} from "../interfaces/IBeacon.sol";
import {IIndexComputer} from "../interfaces/IIndexComputer.sol";
import {IVerifierAdapter} from "../interfaces/IVerifierAdapter.sol";
import {Ownable} from "solady/auth/Ownable.sol";

/// @title BaseBeacon
/// @notice The base implementation of a beacon.
contract BaseBeacon is IBeacon, Ownable {
    /// @notice The current index value.
    uint256 private _index;
    /// @notice The current verifier adapter.
    IVerifierAdapter private _verifierAdapter;
    /// @notice The current index computer.
    IIndexComputer private _indexComputer;

    /// @notice Mapping of encoded proofs that were used to update the index.
    mapping(bytes encodedProof => bool used) public proofUsed;
    /// @notice Mapping of encoded inputs that were used to update the index.
    mapping(bytes encodedInputs => bool used) public inputsUsed;

    /// @notice Initializes the beacon.
    constructor(address owner, IVerifierAdapter verifierAdapter, IIndexComputer indexComputer, uint256 initialIndex) {
        _initializeOwner(owner);
        
        _verifierAdapter = verifierAdapter;
        _indexComputer = indexComputer;

        _index = initialIndex;
    }

    /// @inheritdoc IBeacon
    function index() external view returns (uint256) {
        return _index;
    }

    /// @inheritdoc IBeacon
    function updateIndex(bytes calldata encodedProof, bytes calldata encodedInputs) external {
        if (proofUsed[encodedProof] && inputsUsed[encodedInputs]) revert ProofAlreadyUsed();

        proofUsed[encodedProof] = true;
        inputsUsed[encodedInputs] = true;

        // this verifier adapter should revert if the proof and inputs pair is invalid
        uint256 measurement = _verifierAdapter.verify(encodedProof, encodedInputs);
        _index = _indexComputer.nextIndex(_index, measurement);

        emit IndexUpdated(_index);
    }

    /// @inheritdoc IBeacon
    function verifierAdapter() external view returns (IVerifierAdapter) {
        return _verifierAdapter;
    }

    /// @inheritdoc IBeacon
    function indexComputer() external view returns (IIndexComputer) {
        return _indexComputer;
    }

    /// @inheritdoc IBeacon
    function setVerifierAdapter(IVerifierAdapter newVerifierAdapter) external onlyOwner {
        _verifierAdapter = newVerifierAdapter;
    }

    /// @inheritdoc IBeacon
    function setIndexComputer(IIndexComputer newIndexComputer) external onlyOwner {
        _indexComputer = newIndexComputer;
    }
}
