// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { TernaryToBinary } from "../TernaryToBinary.sol";

/// @title TernaryToBinaryFactory
/// @notice Deploys TernaryToBinary preprocessors.
contract TernaryToBinaryFactory {
    /// @notice Creates a preprocessor with the supplied scale and threshold.
    /// @param measurementScale The raw measurement value that represents one.
    /// @param threshold The relevance margin, in measurement units.
    /// @return preprocessor The newly created TernaryToBinary instance.
    function createPreprocessor(uint256 measurementScale, uint256 threshold) external returns (TernaryToBinary) {
        return new TernaryToBinary(measurementScale, threshold);
    }
}
