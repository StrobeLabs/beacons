// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { Threshold } from "../Threshold.sol";

/// @title ThresholdFactory
/// @notice A factory for creating Threshold preprocessor instances.
contract ThresholdFactory {
    /// @notice Creates a new Threshold preprocessor.
    /// @param measurementScale The measurement scale for the preprocessor.
    /// @param threshold The threshold value.
    /// @return preprocessor The newly created Threshold instance.
    function createPreprocessor(uint256 measurementScale, uint256 threshold) external returns (Threshold) {
        return new Threshold(measurementScale, threshold);
    }
}
