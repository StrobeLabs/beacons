// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { Softmax } from "../Softmax.sol";

/// @title SoftmaxFactory
/// @notice A factory for creating Softmax group transform instances.
contract SoftmaxFactory {
    /// @notice Creates a new Softmax group transform.
    /// @param steepness The steepness parameter.
    /// @param indexScale The index scale parameter.
    /// @return groupTransform The newly created Softmax instance.
    function createGroupTransform(uint256 steepness, uint256 indexScale) external returns (Softmax) {
        return new Softmax(steepness, indexScale);
    }
}
