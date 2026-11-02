// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { Dominance } from "../Dominance.sol";

/// @title DominanceFactory
/// @notice Deploys Dominance contracts.
contract DominanceFactory {
    /// @notice Deploys a Dominance.
    /// @param numClasses The class count, including the irrelevant class at index zero.
    /// @param alpha The prior mass for each relevant class, scaled by 1e18.
    /// @param decay The fraction of the previous state to retain per report, scaled by 1e18.
    /// @param initialEma The initial accumulator for each relevant class, scaled by 1e18.
    /// @return groupFn The deployed Dominance.
    /// @dev The caller must bind the group function to its parent after deployment.
    function createGroupFn(
        uint256 numClasses,
        uint256 alpha,
        uint256 decay,
        uint256[] memory initialEma
    )
        external
        returns (Dominance)
    {
        return new Dominance(numClasses, alpha, decay, initialEma, msg.sender);
    }
}
