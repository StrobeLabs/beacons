// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { IGroupFn } from "../../interfaces/IGroupFn.sol";
import { IGroupTransform } from "../../interfaces/IGroupTransform.sol";
import { IVerifier } from "../../interfaces/IVerifier.sol";

import { GroupManager } from "./GroupManager.sol";

/// @title GroupManagerFactory
/// @notice Deploys GroupManager contracts.
contract GroupManagerFactory {
    /// @notice Deploys a GroupManager.
    /// @param initialIndices The initial indices for each member beacon.
    /// @param verifier The verifier that authenticates prediction reports.
    /// @param groupFn The function that updates z-space indices from a prediction.
    /// @param groupTransform The transform that converts z-space indices into member indices.
    /// @return groupManager The deployed GroupManager.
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
