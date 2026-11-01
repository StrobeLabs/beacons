// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { IGroupFn } from "./IGroupFn.sol";
import { IGroupTransform } from "./IGroupTransform.sol";
import { IMemberBeacon } from "./IMemberBeacon.sol";
import { IProofUpdatable } from "./IProofUpdatable.sol";

/// @title IGroupManager
/// @notice Updates member beacons together from a verified report.
interface IGroupManager is IProofUpdatable {
    /// @notice The number of z-space indices differs from the number of members.
    error InvalidZSpaceIndicesLength();

    /// @notice The number of output indices differs from the number of members.
    error InvalidIndicesLength();

    /// @notice Returns the function that updates member z-space indices.
    /// @return groupFn The group function.
    function groupFn() external view returns (IGroupFn);

    /// @notice Returns the transform that converts z-space indices to member indices.
    /// @return groupTransform The group transform.
    function groupTransform() external view returns (IGroupTransform);

    /// @notice Returns the member beacons in index order.
    /// @return memberBeacons The member beacons.
    function memberBeacons() external view returns (IMemberBeacon[] memory);
}
