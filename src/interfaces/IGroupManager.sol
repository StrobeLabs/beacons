// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { IGroupFn } from "./IGroupFn.sol";
import { IGroupTransform } from "./IGroupTransform.sol";
import { IMemberBeacon } from "./IMemberBeacon.sol";
import { IProofUpdatable } from "./IProofUpdatable.sol";

/// @title IGroupManager
/// @notice Interface for group managers that coordinate updates of member beacons.
interface IGroupManager is IProofUpdatable {
    /// @notice Thrown when the z-space indices length does not match the beacon count.
    error InvalidZSpaceIndicesLength();

    /// @notice Thrown when the indices length does not match the beacon count.
    error InvalidIndicesLength();

    /// @notice Returns the group function.
    /// @return groupFn The group function.
    function groupFn() external view returns (IGroupFn);

    /// @notice Returns the group transform.
    /// @return groupTransform The group transform.
    function groupTransform() external view returns (IGroupTransform);

    /// @notice Returns the member beacons.
    /// @return memberBeacons The member beacons.
    function memberBeacons() external view returns (IMemberBeacon[] memory);
}
