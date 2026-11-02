// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { Identity } from "../Identity.sol";

/// @title IdentityPreprocessorFactory
/// @notice Deploys Identity preprocessors.
contract IdentityPreprocessorFactory {
    /// @notice Creates a preprocessor with the supplied measurement scale.
    /// @param measurementScale The raw measurement value that represents one.
    /// @return preprocessor The newly created Identity instance.
    function createPreprocessor(uint256 measurementScale) external returns (Identity) {
        return new Identity(measurementScale);
    }
}
