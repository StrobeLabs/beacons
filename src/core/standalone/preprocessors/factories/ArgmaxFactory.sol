// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { Argmax } from "../Argmax.sol";

/// @title ArgmaxFactory
/// @notice A factory for creating Argmax preprocessor instances.
contract ArgmaxFactory {
    /// @notice Creates a new Argmax preprocessor.
    /// @param measurementScale The measurement scale for the preprocessor.
    /// @return preprocessor The newly created Argmax instance.
    function createPreprocessor(uint256 measurementScale) external returns (Argmax) {
        return new Argmax(measurementScale);
    }
}
