// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { Softmax } from "../Softmax.sol";

/// @title SoftmaxFactory
/// @notice Deploys Softmax contracts.
contract SoftmaxFactory {
    /// @notice Deploys a Softmax.
    /// @param steepness The positive multiplier for z-space differences, scaled by 1e18.
    /// @param indexScale The scale of the published indices.
    /// @return groupTransform The deployed Softmax.
    function createGroupTransform(uint256 steepness, uint256 indexScale) external returns (Softmax) {
        return new Softmax(steepness, indexScale);
    }
}
