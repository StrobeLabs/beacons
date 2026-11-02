// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { IBeacon } from "../../interfaces/IBeacon.sol";
import { IGroupManager } from "../../interfaces/IGroupManager.sol";
import { IMemberBeacon } from "../../interfaces/IMemberBeacon.sol";
import { ITwAvg } from "../../interfaces/ITwAvg.sol";
import { IUpdatable } from "../../interfaces/IUpdatable.sol";

import { TwAvg } from "../../libraries/TwAvg.sol";

/// @title MemberBeacon
/// @notice Publishes one group member's index and its time-weighted average.
contract MemberBeacon is IMemberBeacon {
    using TwAvg for TwAvg.State;

    /// @dev The only parent permitted to update this member.
    IGroupManager private immutable _GROUP_MANAGER;

    /// @dev The last published index in the configured index scale.
    uint256 private _index;
    /// @dev Timestamp of the last accepted update, initialized at deployment.
    uint256 private _updatedAt;
    /// @dev Circular observation buffer and cumulative time-weighted values.
    TwAvg.State private _twAvgState;

    /*//////////////////////////////////////////////////////////////////////////
                                   CONSTRUCTOR
    //////////////////////////////////////////////////////////////////////////*/

    /// @notice Sets the manager and starts the index history at the initial value.
    /// @param groupManager_ The manager authorized to update this member beacon.
    /// @param initialIndex The creator-supplied initial index, using the consumer's index scale.
    constructor(IGroupManager groupManager_, uint256 initialIndex) {
        _GROUP_MANAGER = groupManager_;
        _index = initialIndex;
        _updatedAt = block.timestamp;

        _twAvgState.initialize(uint32(block.timestamp));
    }

    /*//////////////////////////////////////////////////////////////////////////
                                 BEACON INTERFACE
    //////////////////////////////////////////////////////////////////////////*/

    /// @inheritdoc IMemberBeacon
    function groupManager() external view override returns (IGroupManager) {
        return _GROUP_MANAGER;
    }

    /// @inheritdoc IBeacon
    function index() external view override returns (uint256 index_, uint256 updatedAt) {
        return (_index, _updatedAt);
    }

    /// @inheritdoc ITwAvg
    function twAvg(uint32 secondsAgo) external view override returns (uint256) {
        return _twAvgState.timeWeightedAvg(secondsAgo, uint32(block.timestamp), _index);
    }

    /// @inheritdoc ITwAvg
    function increaseCardinalityCap(uint16 newCap) external override {
        _twAvgState.increaseCardinalityCap(newCap);
    }

    /// @inheritdoc IUpdatable
    function update(uint256 nextIndex) external override {
        require(msg.sender == address(_GROUP_MANAGER), UnauthorizedUpdate());

        // The previous index applies to the interval that just ended.
        _twAvgState.write(uint32(block.timestamp), _index);

        _index = nextIndex;
        _updatedAt = block.timestamp;

        emit IndexUpdated(nextIndex);
    }
}
