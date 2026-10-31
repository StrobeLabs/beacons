// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { IBeacon } from "./IBeacon.sol";
import { IGroupManager } from "./IGroupManager.sol";
import { IUpdatable } from "./IUpdatable.sol";

/// @title IMemberBeacon
/// @notice Interface for beacons that are members of a group.
interface IMemberBeacon is IBeacon, IUpdatable {
    /// @notice Thrown when the caller of update() is not the group manager.
    error UnauthorizedUpdate();

    /// @notice Returns the beacon's group manager.
    /// @return groupManager The group manager.
    function groupManager() external view returns (IGroupManager);
}
