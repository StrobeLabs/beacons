// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { WeightedSum } from "../WeightedSum.sol";

/// @title WeightedSumFactory
/// @notice A factory for creating WeightedSum composer instances.
contract WeightedSumFactory {
    /// @notice Creates a new WeightedSum composer.
    /// @param weights The weights for the composer.
    /// @return composer The newly created WeightedSum instance.
    function createComposer(uint256[] memory weights) external returns (WeightedSum) {
        return new WeightedSum(weights);
    }
}
