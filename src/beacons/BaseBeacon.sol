// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import {IBeacon} from "../interfaces/IBeacon.sol";
import {IIndexEngine} from "../interfaces/IIndexEngine.sol";
import {IVerifierAdapter} from "../interfaces/IVerifierAdapter.sol";
import {Ownable} from "@solady/src/auth/Ownable.sol";

/// @title BaseBeacon
/// @notice The base implementation of a beacon.
contract BaseBeacon is IBeacon, Ownable {
    /// @notice The current index value.
    uint256 private _index;
    /// @notice The current verifier adapter.
    IVerifierAdapter private _verifierAdapter;
    /// @notice The current index engine.
    IIndexEngine private _indexEngine;

    constructor(address owner, IVerifierAdapter adapter, IIndexEngine engine, uint256 initialIndex) {
        _initializeOwner(owner);

        _verifierAdapter = adapter;
        _indexEngine = engine;
        _index = initialIndex;
    }

    /// @inheritdoc IBeacon
    function index() public view returns (uint256) {
        return _index;
    }

    /// @inheritdoc IBeacon
    function updateIndex(bytes calldata proof, bytes calldata inputs) public virtual {
        // this verifier adapter should revert if the proof and inputs pair is invalid
        uint256 measurement = _verifierAdapter.verify(proof, inputs);
        _index = _indexEngine.nextIndex(_index, measurement);

        emit IndexUpdated(_index);
    }

    /// @inheritdoc IBeacon
    function verifierAdapter() external view returns (IVerifierAdapter) {
        return _verifierAdapter;
    }

    /// @inheritdoc IBeacon
    function indexEngine() external view returns (IIndexEngine) {
        return _indexEngine;
    }

    /// @inheritdoc IBeacon
    function setVerifierAdapter(IVerifierAdapter newVerifierAdapter) external onlyOwner {
        _verifierAdapter = newVerifierAdapter;
    }

    /// @inheritdoc IBeacon
    function setIndexEngine(IIndexEngine newIndexEngine) external onlyOwner {
        _indexEngine = newIndexEngine;
    }
}
