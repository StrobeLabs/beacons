// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { GMNormalize } from "../GMNormalize.sol";

/// @title GMNormalizeFactory
/// @notice A factory for creating GMNormalize group transform instances.
contract GMNormalizeFactory {
    /// @notice Creates a new GMNormalize group transform.
    /// @param indexScale The index scale parameter.
    /// @return groupTransform The newly created GMNormalize instance.
    function createGroupTransform(uint256 indexScale) external returns (GMNormalize) {
        return new GMNormalize(indexScale);
    }
}
