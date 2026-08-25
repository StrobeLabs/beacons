// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import {IBeacon} from "../../interfaces/IBeacon.sol";
import {IComposer} from "../../interfaces/IComposer.sol";
import {ICompositeBeacon} from "../../interfaces/ICompositeBeacon.sol";
import {ITwAvg} from "../../interfaces/ITwAvg.sol";
import {TwAvg} from "../../libraries/TwAvg.sol";

/// @title CompositeBeacon
/// @notice A composite beacon whose index is a computation on multiple reference beacon indices.
contract CompositeBeacon is ICompositeBeacon {
    using TwAvg for TwAvg.State;

    IComposer private immutable COMPOSER;
    uint256 private immutable REFERENCE_BEACON_COUNT;
    address private immutable KEEPER;

    IBeacon[] private _referenceBeacons;
    uint256 private _lastIndex;
    TwAvg.State private _twAvgState;

    constructor(IBeacon[] memory referenceBeacons_, IComposer composer_, address keeper_) {
        if (keeper_ == address(0)) revert InvalidKeeper();

        _referenceBeacons = referenceBeacons_;
        REFERENCE_BEACON_COUNT = referenceBeacons_.length;
        COMPOSER = composer_;
        KEEPER = keeper_;

        // perform an index read to ensure no circular dependencies, and seed the last sampled value
        _lastIndex = indexWithoutTimestamp();

        _twAvgState.initialize(uint32(block.timestamp));
    }

    /// @inheritdoc ICompositeBeacon
    function referenceBeacons() external view returns (IBeacon[] memory) {
        return _referenceBeacons;
    }

    /// @inheritdoc ICompositeBeacon
    function composer() external view returns (IComposer) {
        return COMPOSER;
    }

    /// @inheritdoc ICompositeBeacon
    function keeper() external view returns (address) {
        return KEEPER;
    }

    /// @inheritdoc IBeacon
    /// @dev Reads each reference beacon's `index()` live; it does NOT take an atomic constituent
    ///      snapshot. Because reference beacons update independently, the composite can transiently
    ///      reflect a mix of updated and not-yet-updated constituent rounds (front-/back-runnable
    ///      around a constituent update). This is a deliberate live, unsynchronized read: consumers
    ///      that require synchronized basket pricing should use keeper-sampled snapshots, a TWAP (via
    ///      `twAvg`), or round/timestamp-aware composition rather than this raw live read.
    /// @dev `updatedAt` is the oldest constituent timestamp.
    function index() public view returns (uint256 index_, uint256 updatedAt) {
        uint256[] memory indices = new uint256[](REFERENCE_BEACON_COUNT);
        updatedAt = type(uint256).max;

        for (uint256 i = 0; i < REFERENCE_BEACON_COUNT; i++) {
            uint256 t;
            (indices[i], t) = _referenceBeacons[i].index();
            if (t < updatedAt) updatedAt = t;
        }

        index_ = COMPOSER.compose(indices);
    }

    /// @inheritdoc IBeacon
    function indexWithoutTimestamp() public view returns (uint256) {
        (uint256 index_,) = index();
        return index_;
    }

    /// @inheritdoc ITwAvg
    /// @dev Extrapolates from the keeper-sampled `_lastIndex`, not a live `index()` recompute. Using the live
    ///      composition here would let a constituent beacon updated just before this call backfill the whole
    ///      interval since the last keeper `update()`, defeating the manipulation resistance the TWAP exists to
    ///      provide. `_lastIndex` bounds the extrapolation to the keeper cadence.
    function twAvg(uint32 secondsAgo) external view returns (uint256) {
        return _twAvgState.timeWeightedAvg(secondsAgo, uint32(block.timestamp), _lastIndex);
    }

    /// @inheritdoc ICompositeBeacon
    function update() external {
        if (msg.sender != KEEPER) revert UnauthorizedUpdate();

        // record the previously sampled index over the elapsed interval, then sample the current value
        _twAvgState.write(uint32(block.timestamp), _lastIndex);
        _lastIndex = indexWithoutTimestamp();

        emit IndexUpdated(_lastIndex);
    }

    /// @inheritdoc ITwAvg
    function increaseCardinalityCap(uint16 newCap) external {
        _twAvgState.increaseCardinalityCap(newCap);
    }
}
