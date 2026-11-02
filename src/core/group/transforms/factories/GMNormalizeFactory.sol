// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { GMNormalize } from "../GMNormalize.sol";

/// @title GMNormalizeFactory
/// @notice Deploys GMNormalize contracts.
contract GMNormalizeFactory {
    /// @notice Deploys a GMNormalize.
    /// @param indexScale The scale of the published indices.
    /// @return groupTransform The deployed GMNormalize.
    function createGroupTransform(uint256 indexScale) external returns (GMNormalize) {
        return new GMNormalize(indexScale);
    }
}
