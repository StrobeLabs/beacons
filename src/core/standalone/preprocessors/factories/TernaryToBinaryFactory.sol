// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { TernaryToBinary } from "../TernaryToBinary.sol";

/// @title TernaryToBinaryFactory
/// @notice A factory for creating TernaryToBinary preprocessor instances.
contract TernaryToBinaryFactory {
    /// @notice Creates a new TernaryToBinary preprocessor.
    /// @param measurementScale The measurement scale for the preprocessor.
    /// @param threshold The threshold value.
    /// @return preprocessor The newly created TernaryToBinary instance.
    function createPreprocessor(uint256 measurementScale, uint256 threshold) external returns (TernaryToBinary) {
        return new TernaryToBinary(measurementScale, threshold);
    }
}
