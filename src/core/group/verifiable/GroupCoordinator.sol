// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import {IGroupCoordinator} from "../../../interfaces/IGroupCoordinator.sol";
import {IGroupIndexEngine} from "../../../interfaces/IGroupIndexEngine.sol";
import {IGroupVerifierAdapter} from "../../../interfaces/IGroupVerifierAdapter.sol";
import {IVerifiableBeacon} from "../../../interfaces/IVerifiableBeacon.sol";
import {Ownable} from "@solady/src/auth/Ownable.sol";

/// @title GroupCoordinator
/// @notice Orchestrates updates for a group of VerifiableBeacon members
/// @dev Each update verifies a single proof, computes all indices, then triggers member updates
contract GroupCoordinator is IGroupCoordinator, Ownable {
    /// @notice The group verifier adapter
    IGroupVerifierAdapter private _groupVerifierAdapter;
    /// @notice The group index engine
    IGroupIndexEngine private _groupIndexEngine;
    /// @notice Array of member beacons
    IVerifiableBeacon[] private _members;
    /// @notice Latest computed indices for each class
    uint256[] private _latestIndices;

    /// @param owner The owner of this coordinator
    /// @param groupAdapter The group verifier adapter
    /// @param groupEngine The group index engine
    /// @param memberBeacons The array of member VerifiableBeacon instances
    constructor(
        address owner,
        IGroupVerifierAdapter groupAdapter,
        IGroupIndexEngine groupEngine,
        IVerifiableBeacon[] memory memberBeacons
    ) {
        _initializeOwner(owner);

        uint256 numClasses = groupEngine.classCount();
        if (memberBeacons.length != numClasses) revert LengthMismatch();

        _groupVerifierAdapter = groupAdapter;
        _groupIndexEngine = groupEngine;
        _members = memberBeacons;

        // Initialize latest indices from engine's current state
        _latestIndices = groupEngine.indices();
    }

    /// @inheritdoc IGroupCoordinator
    function updateGroup(bytes calldata proof, bytes calldata inputs) external {
        // Step 1: Verify proof and get measurements
        uint256[] memory measurements = _groupVerifierAdapter.verifyGroup(proof, inputs);

        // Step 2: Compute new indices via group engine
        _latestIndices = _groupIndexEngine.nextIndices(measurements);

        // Step 3: Trigger each member's updateIndex (they read from latestIndex)
        uint256 count = _members.length;
        for (uint256 i = 0; i < count; i++) {
            _members[i].updateIndex("", "");
        }

        emit GroupUpdated(_latestIndices);
    }

    /// @inheritdoc IGroupCoordinator
    function latestIndex(uint256 classIndex) external view returns (uint256) {
        return _latestIndices[classIndex];
    }

    /// @inheritdoc IGroupCoordinator
    function members() external view returns (IVerifiableBeacon[] memory) {
        return _members;
    }

    /// @inheritdoc IGroupCoordinator
    function classCount() external view returns (uint256) {
        return _members.length;
    }

    /// @inheritdoc IGroupCoordinator
    function groupVerifierAdapter() external view returns (IGroupVerifierAdapter) {
        return _groupVerifierAdapter;
    }

    /// @inheritdoc IGroupCoordinator
    function groupIndexEngine() external view returns (IGroupIndexEngine) {
        return _groupIndexEngine;
    }

    /// @notice Sets a new group verifier adapter
    /// @param newAdapter The new group verifier adapter
    function setGroupVerifierAdapter(IGroupVerifierAdapter newAdapter) external onlyOwner {
        _groupVerifierAdapter = newAdapter;
        emit GroupVerifierAdapterUpdated(newAdapter);
    }

    /// @notice Sets a new group index engine
    /// @param newEngine The new group index engine
    function setGroupIndexEngine(IGroupIndexEngine newEngine) external onlyOwner {
        if (newEngine.classCount() != _members.length) revert LengthMismatch();
        _groupIndexEngine = newEngine;
        _latestIndices = newEngine.indices();
        emit GroupIndexEngineUpdated(newEngine);
    }
}
