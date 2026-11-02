// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { Unbounded } from "../Unbounded.sol";

/// @title UnboundedFactory
/// @notice Deploys exponential index transforms.
contract UnboundedFactory {
    /// @notice Creates a transform that returns initialIndex at z = 0.
    /// @param initialIndex The initial index value.
    /// @return transform The newly created Unbounded instance.
    function createTransform(uint256 initialIndex) external returns (Unbounded) {
        return new Unbounded(initialIndex);
    }
}
