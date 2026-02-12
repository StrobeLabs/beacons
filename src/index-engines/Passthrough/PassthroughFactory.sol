// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import {Passthrough} from "./Passthrough.sol";

/// @title PassthroughFactory
/// @notice A factory for creating Passthrough index engines.
contract PassthroughFactory {
    /// @notice Creates a new Passthrough index engine.
    /// @return passthrough The newly created Passthrough index engine.
    function createPassthrough() external returns (Passthrough) {
        return new Passthrough();
    }
}
