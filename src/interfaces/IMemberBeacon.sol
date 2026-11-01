// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { IBeacon } from "./IBeacon.sol";
import { IGroupManager } from "./IGroupManager.sol";
import { IUpdatable } from "./IUpdatable.sol";

/// @title IMemberBeacon
/// @notice Publishes one member index under the control of its group manager.
interface IMemberBeacon is IBeacon, IUpdatable {
    /// @notice Only the group manager can call update().
    error UnauthorizedUpdate();

    /// @notice Returns the beacon's group manager.
    /// @return groupManager The group manager.
    function groupManager() external view returns (IGroupManager);
}
