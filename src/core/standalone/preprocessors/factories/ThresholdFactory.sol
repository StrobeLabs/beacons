// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { Threshold } from "../Threshold.sol";

/// @title ThresholdFactory
/// @notice Deploys Threshold preprocessors.
contract ThresholdFactory {
    /// @notice Creates a preprocessor with the supplied scale and threshold.
    /// @param measurementScale The raw measurement value that represents one.
    /// @param threshold The classification threshold, in measurement units.
    /// @return preprocessor The newly created Threshold instance.
    function createPreprocessor(uint256 measurementScale, uint256 threshold) external returns (Threshold) {
        return new Threshold(measurementScale, threshold);
    }
}
