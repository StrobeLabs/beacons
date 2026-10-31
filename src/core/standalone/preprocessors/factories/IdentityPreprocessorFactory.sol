// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { Identity } from "../Identity.sol";

/// @title IdentityPreprocessorFactory
/// @notice A factory for creating Identity preprocessor instances.
contract IdentityPreprocessorFactory {
    /// @notice Creates a new Identity preprocessor.
    /// @param measurementScale The measurement scale for the preprocessor.
    /// @return preprocessor The newly created Identity instance.
    function createPreprocessor(uint256 measurementScale) external returns (Identity) {
        return new Identity(measurementScale);
    }
}
