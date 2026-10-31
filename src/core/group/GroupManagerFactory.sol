// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { IGroupFn } from "../../interfaces/IGroupFn.sol";
import { IGroupTransform } from "../../interfaces/IGroupTransform.sol";
import { IVerifier } from "../../interfaces/IVerifier.sol";

import { GroupManager } from "./GroupManager.sol";

/// @title GroupManagerFactory
/// @notice A factory for creating GroupManager instances with generic components.
contract GroupManagerFactory {
    /// @notice Creates a new GroupManager.
    /// @param initialIndices The initial indices for each member beacon.
    /// @param verifier The verifier instance.
    /// @param groupFn The group function instance.
    /// @param groupTransform The group transform instance.
    /// @return groupManager The newly created GroupManager instance.
    function createGroupManager(
        uint256[] memory initialIndices,
        IVerifier verifier,
        IGroupFn groupFn,
        IGroupTransform groupTransform
    )
        external
        returns (GroupManager)
    {
        return new GroupManager(initialIndices, verifier, groupFn, groupTransform);
    }
}
