// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import {IBeacon} from "../../../interfaces/IBeacon.sol";
import {ICompositeBeacon} from "../../../interfaces/ICompositeBeacon.sol";
import {IIndexComposer} from "../../../interfaces/IIndexComposer.sol";
import {ITwAvg} from "../../../interfaces/ITwAvg.sol";
import {TwAvg} from "../../../libraries/TwAvg.sol";
import {Ownable} from "@solady/src/auth/Ownable.sol";
import {SafeCastLib} from "@solady/src/utils/SafeCastLib.sol";

/// @title CompositeBeacon
/// @notice The implementation of a composite beacon.
contract CompositeBeacon is ICompositeBeacon, Ownable {
    using SafeCastLib for uint256;
    using TwAvg for TwAvg.State;

    /// @notice The components of the composite beacon.
    IBeacon[] private _components;

    /// @notice Mapping for O(1) component existence check.
    mapping(IBeacon => bool) private _isComponent;

    /// @notice The index composer of the composite beacon.
    IIndexComposer private _indexComposer;

    /// @notice The state used to track and calculate a time weighted average of index.
    TwAvg.State public twAvgState;

    constructor(address owner, IBeacon[] memory componentBeacons, IIndexComposer composer) {
        _initializeOwner(owner);
        _indexComposer = composer;

        uint256 len = componentBeacons.length;
        for (uint256 i = 0; i < len; i++) {
            IBeacon component = componentBeacons[i];
            if (_isComponent[component]) revert ComponentAlreadyExists();
            if (!composer.canAdd(component)) revert ComponentNotConfigured();
            _isComponent[component] = true;
        }
        _components = componentBeacons;

        twAvgState.initialize(block.timestamp.toUint32());
    }

    /// @inheritdoc IBeacon
    function index() public returns (uint256 compositeIndex) {
        uint256 componentsLength = _components.length;
        uint256[] memory componentIndices = new uint256[](componentsLength);

        for (uint256 i = 0; i < componentsLength; i++) {
            componentIndices[i] = _components[i].index();
        }

        compositeIndex = _indexComposer.compose(_components, componentIndices);
        twAvgState.write(block.timestamp.toUint32(), compositeIndex);
    }

    /// @inheritdoc ICompositeBeacon
    function components() external view returns (IBeacon[] memory) {
        return _components;
    }

    /// @inheritdoc ICompositeBeacon
    function indexComposer() external view returns (IIndexComposer) {
        return _indexComposer;
    }

    /// @inheritdoc ICompositeBeacon
    function addComponent(IBeacon component) external onlyOwner {
        if (_isComponent[component]) revert ComponentAlreadyExists();
        if (!_indexComposer.canAdd(component)) revert ComponentNotConfigured();

        _components.push(component);
        _isComponent[component] = true;

        // Validates component is callable and no circular dependencies exist.
        // Reverts if component is invalid (zero address, no code) or if
        // calling index() creates infinite recursion.
        index();

        emit ComponentAdded(component);
    }

    /// @inheritdoc ICompositeBeacon
    function removeComponent(IBeacon component) external onlyOwner {
        if (!_isComponent[component]) revert ComponentNotFound();

        // Find and remove (swap with last element for O(1) removal)
        uint256 len = _components.length;
        for (uint256 i = 0; i < len; i++) {
            if (_components[i] == component) {
                _components[i] = _components[len - 1];
                _components.pop();
                break;
            }
        }

        _isComponent[component] = false;
        emit ComponentRemoved(component);
    }

    /// @notice Sets the index composer for the composite beacon.
    /// @param newIndexComposer The new index composer.
    function setIndexComposer(IIndexComposer newIndexComposer) external onlyOwner {
        _indexComposer = newIndexComposer;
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
