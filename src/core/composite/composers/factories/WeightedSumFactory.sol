// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { WeightedSum } from "../WeightedSum.sol";

/// @title WeightedSumFactory
/// @notice Deploys WeightedSum contracts.
contract WeightedSumFactory {
    /// @notice Deploys a WeightedSum.
    /// @param weights One weight per constituent, scaled by 1e18. The sum may differ from 1e18.
    /// @return composer The deployed WeightedSum.
    function createComposer(uint256[] memory weights) external returns (WeightedSum) {
        return new WeightedSum(weights);
    }
}
