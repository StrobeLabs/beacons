// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { Dominance } from "../Dominance.sol";

/// @title DominanceFactory
/// @notice A factory for creating Dominance group function instances.
contract DominanceFactory {
    /// @notice Creates a new Dominance group function.
    /// @param numClasses The number of classes.
    /// @param alpha The alpha parameter.
    /// @param decay The decay parameter.
    /// @param initialEma The initial EMA values.
    /// @return groupFn The newly created Dominance instance, bindable by the caller.
    /// @dev The caller (msg.sender) becomes the component's binder and must bind it to its parent.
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
