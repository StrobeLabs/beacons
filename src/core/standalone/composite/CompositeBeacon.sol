// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import {IBeacon} from "../../../interfaces/IBeacon.sol";
import {ICompositeBeacon} from "../../../interfaces/ICompositeBeacon.sol";
import {IIndexComposer} from "../../../interfaces/IIndexComposer.sol";
import {ITwAvg} from "../../../interfaces/ITwAvg.sol";
import {TwAvg} from "../../../libraries/TwAvg.sol";
import {Ownable} from "@solady/src/auth/Ownable.sol";
import {EnumerableSetLib} from "@solady/src/utils/EnumerableSetLib.sol";
import {SafeCastLib} from "@solady/src/utils/SafeCastLib.sol";

/// @title CompositeBeacon
/// @notice The implementation of a composite beacon.
contract CompositeBeacon is ICompositeBeacon, Ownable {
    using SafeCastLib for uint256;
    using TwAvg for TwAvg.State;
    using EnumerableSetLib for EnumerableSetLib.AddressSet;

    /// @notice The components of the composite beacon.
    EnumerableSetLib.AddressSet private _componentSet;

    /// @notice The index composer of the composite beacon.
    IIndexComposer private _indexComposer;

    /// @notice The state used to track and calculate a time weighted average of index.
    TwAvg.State public twAvgState;

    constructor(address owner, IBeacon[] memory componentBeacons, IIndexComposer composer) {
        _initializeOwner(owner);
        _indexComposer = composer;

        uint256 len = componentBeacons.length;
        if (len == 0) revert MinimumComponentsRequired();
        if (!composer.configured(componentBeacons)) revert ComponentNotConfigured();

        for (uint256 i = 0; i < len; i++) {
            bool added = _componentSet.add(address(componentBeacons[i]));
            if (!added) revert ComponentAlreadyExists();
        }

        twAvgState.initialize(block.timestamp.toUint32());

        // Validates components are callable and no circular dependencies exist.
        index();
    }

    /// @inheritdoc IBeacon
    function index() public returns (uint256 compositeIndex) {
        IBeacon[] memory beacons = components();
        uint256 len = beacons.length;
        uint256[] memory indices = new uint256[](len);

        for (uint256 i = 0; i < len; i++) {
            indices[i] = beacons[i].index();
        }

        compositeIndex = _indexComposer.compose(beacons, indices);
        twAvgState.write(block.timestamp.toUint32(), compositeIndex);

        emit IndexUpdated(compositeIndex);
    }

    /// @inheritdoc ICompositeBeacon
    function components() public view returns (IBeacon[] memory beacons) {
        address[] memory addresses = _componentSet.values();
        /// @solidity memory-safe-assembly
        assembly {
            beacons := addresses
        }
    }

    /// @inheritdoc ICompositeBeacon
    function indexComposer() external view returns (IIndexComposer) {
        return _indexComposer;
    }

    /// @inheritdoc ICompositeBeacon
    function addComponent(IBeacon component) external onlyOwner {
        if (!_indexComposer.configured(component)) revert ComponentNotConfigured();

        bool added = _componentSet.add(address(component));
        if (!added) revert ComponentAlreadyExists();

        // Validates component is callable and no circular dependencies exist.
        index();

        emit ComponentAdded(component);
    }

    /// @inheritdoc ICompositeBeacon
    function removeComponent(IBeacon component) external onlyOwner {
        if (_componentSet.length() == 1) revert MinimumComponentsRequired();

        bool removed = _componentSet.remove(address(component));
        if (!removed) revert ComponentNotFound();

        // Validates remaining components are callable and no circular dependencies exist.
        index();

        emit ComponentRemoved(component);
    }

    /// @notice Sets the index composer for the composite beacon.
    /// @param newIndexComposer The new index composer.
    function setIndexComposer(IIndexComposer newIndexComposer) external onlyOwner {
        if (!newIndexComposer.configured(components())) revert ComponentNotConfigured();
        _indexComposer = newIndexComposer;

        emit IndexComposerUpdated(newIndexComposer);
    }

    /// @inheritdoc ITwAvg
    function twAvg(uint32 secondsAgo) external returns (uint256) {
        uint256 compositeIndex = index();
        return twAvgState.timeWeightedAvg(secondsAgo, block.timestamp.toUint32(), compositeIndex);
    }

    /// @inheritdoc ITwAvg
    function increaseCardinalityCap(uint16 newCap) external override {
        twAvgState.increaseCardinalityCap(newCap);
    }
}
