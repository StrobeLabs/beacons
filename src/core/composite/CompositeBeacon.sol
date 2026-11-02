// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { IBeacon } from "../../interfaces/IBeacon.sol";
import { IComposer } from "../../interfaces/IComposer.sol";
import { ICompositeBeacon } from "../../interfaces/ICompositeBeacon.sol";
import { ITwAvg } from "../../interfaces/ITwAvg.sol";

import { TwAvg } from "../../libraries/TwAvg.sol";

/// @title CompositeBeacon
/// @notice Combines live constituent indices and records keeper samples for the time-weighted average.
contract CompositeBeacon is ICompositeBeacon {
    using TwAvg for TwAvg.State;

    /// @dev Combines constituent indices into the basket value.
    IComposer private immutable _COMPOSER;
    /// @dev Number of constituent feeds fixed at construction.
    uint256 private immutable _REFERENCE_BEACON_COUNT;
    /// @dev The only address permitted to sample the basket for its time-weighted average.
    address private immutable _KEEPER;

    /// @dev Constituents that supply the current basket indices.
    IBeacon[] private _referenceBeacons;
    /// @dev The last keeper-sampled basket value used for time-weighted history.
    uint256 private _lastIndex;
    /// @dev Circular observation buffer and cumulative time-weighted values.
    TwAvg.State private _twAvgState;

    /*//////////////////////////////////////////////////////////////////////////
                                   CONSTRUCTOR
    //////////////////////////////////////////////////////////////////////////*/

    /// @notice Sets the constituents, composer, and keeper, then samples the initial basket value.
    /// @param referenceBeacons_ The constituent beacons read by the live basket.
    /// @param composer_ The composer that combines constituent indices.
    /// @param keeper_ The address authorized to sample the basket for its time-weighted average.
    constructor(IBeacon[] memory referenceBeacons_, IComposer composer_, address keeper_) {
        require(keeper_ != address(0), InvalidKeeper());

        _referenceBeacons = referenceBeacons_;
        _REFERENCE_BEACON_COUNT = referenceBeacons_.length;
        _COMPOSER = composer_;
        _KEEPER = keeper_;

        // The initial sample requires a successful read of every constituent and the composer.
        (_lastIndex,) = index();

        _twAvgState.initialize(uint32(block.timestamp));
    }

    /*//////////////////////////////////////////////////////////////////////////
                                 BEACON INTERFACE
    //////////////////////////////////////////////////////////////////////////*/

    /// @inheritdoc ICompositeBeacon
    function referenceBeacons() external view override returns (IBeacon[] memory) {
        return _referenceBeacons;
    }

    /// @inheritdoc ICompositeBeacon
    function composer() external view override returns (IComposer) {
        return _COMPOSER;
    }

    /// @inheritdoc ICompositeBeacon
    function keeper() external view override returns (address) {
        return _KEEPER;
    }

    /// @inheritdoc ICompositeBeacon
    function index() public view override returns (uint256 index_, uint256 updatedAt) {
        uint256[] memory indices = new uint256[](_REFERENCE_BEACON_COUNT);
        updatedAt = type(uint256).max;

        for (uint256 i = 0; i < _REFERENCE_BEACON_COUNT; i++) {
            uint256 t;
            (indices[i], t) = _referenceBeacons[i].index();
            if (t < updatedAt) updatedAt = t;
        }

        index_ = _COMPOSER.compose(indices);
    }

    /// @inheritdoc ICompositeBeacon
    function twAvg(uint32 secondsAgo) external view override returns (uint256) {
        return _twAvgState.timeWeightedAvg(secondsAgo, uint32(block.timestamp), _lastIndex);
    }

    /// @inheritdoc ICompositeBeacon
    function update() external override {
        require(msg.sender == _KEEPER, UnauthorizedUpdate());

        // The previous sample applies to the entire interval that just ended.
        _twAvgState.write(uint32(block.timestamp), _lastIndex);
        (_lastIndex,) = index();

        emit IndexUpdated(_lastIndex);
    }

    /// @inheritdoc ITwAvg
    function increaseCardinalityCap(uint16 newCap) external override {
        _twAvgState.increaseCardinalityCap(newCap);
    }
}
