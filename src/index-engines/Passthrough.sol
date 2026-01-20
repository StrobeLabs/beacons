// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import {IIndexEngine} from "../interfaces/IIndexEngine.sol";

/// @title Passthrough
/// @notice An index engine that outputs the given index value unchanged, with no state-dependent computation.
contract Passthrough is IIndexEngine {
    /// @inheritdoc IIndexEngine
    /// @dev measurement will be the next index value.
    function nextIndex(uint256 index, uint256 measurement) external view returns (uint256) {
        return measurement;
    }
}
