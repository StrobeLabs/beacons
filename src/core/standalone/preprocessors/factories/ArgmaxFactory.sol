// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { Argmax } from "../Argmax.sol";

/// @title ArgmaxFactory
/// @notice Deploys Argmax preprocessors.
contract ArgmaxFactory {
    /// @notice Creates a preprocessor with the supplied measurement scale.
    /// @param measurementScale The raw measurement value that represents one.
    /// @return preprocessor The newly created Argmax instance.
    function createPreprocessor(uint256 measurementScale) external returns (Argmax) {
        return new Argmax(measurementScale);
    }
}
