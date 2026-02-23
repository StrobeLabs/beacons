// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import {IBeacon} from "../../interfaces/IBeacon.sol";
import {IGroupManager} from "../../interfaces/IGroupManager.sol";
import {IMemberBeacon} from "../../interfaces/IMemberBeacon.sol";
import {ITwAvg} from "../../interfaces/ITwAvg.sol";
import {IUpdatable} from "../../interfaces/IUpdatable.sol";
import {TwAvg} from "../../libraries/TwAvg.sol";

/// @title MemberBeacon
/// @notice A beacon that is a member of a group.
contract MemberBeacon is IMemberBeacon {
    using TwAvg for TwAvg.State;

    /// @notice Thrown when the caller of update() is not the group manager.
    error UnauthorizedUpdate();

    IGroupManager private immutable GROUP_MANAGER;

    uint256 private _index;
    TwAvg.State private _twAvgState;

    constructor(IGroupManager _groupManager, uint256 _initialIndex) {
        GROUP_MANAGER = _groupManager;
        _index = _initialIndex;

        _twAvgState.initialize(uint32(block.timestamp));
    }

    /// @inheritdoc IMemberBeacon
    function groupManager() external view returns (IGroupManager) {
        return GROUP_MANAGER;
    }

    /// @inheritdoc IBeacon
    function index() external view returns (uint256) {
        return _index;
    }

    /// @inheritdoc ITwAvg
    function twAvg(uint32 secondsAgo) external view returns (uint256) {
        return _twAvgState.timeWeightedAvg(secondsAgo, uint32(block.timestamp), _index);
    }

    /// @inheritdoc ITwAvg
    function increaseCardinalityCap(uint16 newCap) external {
        _twAvgState.increaseCardinalityCap(newCap);
    }

    /// @inheritdoc IUpdatable
    function update(uint256 nextIndex) external {
        if (msg.sender != address(GROUP_MANAGER)) revert UnauthorizedUpdate();

        _index = nextIndex;
        _twAvgState.write(uint32(block.timestamp), nextIndex);

        emit IndexUpdated(nextIndex);
    }
}
