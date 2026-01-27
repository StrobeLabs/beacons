// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import {IBeacon} from "../../../interfaces/IBeacon.sol";
import {IIndexEngine} from "../../../interfaces/IIndexEngine.sol";
import {ITwAvg} from "../../../interfaces/ITwAvg.sol";
import {IVerifiableBeacon} from "../../../interfaces/IVerifiableBeacon.sol";
import {IVerifierAdapter} from "../../../interfaces/IVerifierAdapter.sol";
import {TwAvg} from "../../../libraries/TwAvg.sol";
import {Ownable} from "@solady/src/auth/Ownable.sol";
import {SafeCastLib} from "@solady/src/utils/SafeCastLib.sol";

/// @title VerifiableBeacon
/// @notice The implementation of a verifiable beacon.
contract VerifiableBeacon is IVerifiableBeacon, Ownable {
    using SafeCastLib for uint256;
    using TwAvg for TwAvg.State;

    /// @notice The current index value.
    uint256 private _index;
    /// @notice The current verifier adapter.
    IVerifierAdapter private _verifierAdapter;
    /// @notice The current index engine.
    IIndexEngine private _indexEngine;

    /// @notice The state used to track and calculate a time weighted average of index.
    TwAvg.State public twAvgState;

    constructor(address owner, IVerifierAdapter adapter, IIndexEngine engine, uint256 initialIndex) {
        _initializeOwner(owner);

        _verifierAdapter = adapter;
        _indexEngine = engine;
        _index = initialIndex;

        twAvgState.initialize(block.timestamp.toUint32());
    }

    /// @inheritdoc IBeacon
    function index() public view returns (uint256) {
        return _index;
    }

    /// @inheritdoc IVerifiableBeacon
    function updateIndex(bytes calldata proof, bytes calldata inputs) public virtual {
        // this verifier adapter should revert if the proof and inputs pair is invalid
        uint256 measurement = _verifierAdapter.verify(proof, inputs);
        _index = _indexEngine.nextIndex(_index, measurement);

        twAvgState.write(block.timestamp.toUint32(), _index);
        emit IndexUpdated(_index);
    }

    /// @inheritdoc IVerifiableBeacon
    function verifierAdapter() external view returns (IVerifierAdapter) {
        return _verifierAdapter;
    }

    /// @inheritdoc IVerifiableBeacon
    function indexEngine() external view returns (IIndexEngine) {
        return _indexEngine;
    }

    /// @inheritdoc IVerifiableBeacon
    function setVerifierAdapter(IVerifierAdapter newVerifierAdapter) external onlyOwner {
        _verifierAdapter = newVerifierAdapter;
    }

    /// @inheritdoc IVerifiableBeacon
    function setIndexEngine(IIndexEngine newIndexEngine) external onlyOwner {
        _indexEngine = newIndexEngine;
    }

    /// @inheritdoc ITwAvg
    function twAvg(uint32 secondsAgo) external view returns (uint256) {
        return twAvgState.timeWeightedAvg(secondsAgo, block.timestamp.toUint32(), _index);
    }

    /// @inheritdoc ITwAvg
    function increaseCardinalityCap(uint16 newCap) external override {
        twAvgState.increaseCardinalityCap(newCap);
    }
}
