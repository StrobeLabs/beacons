// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import {IPreprocessor} from "../../../interfaces/IPreprocessor.sol";
import {WAD} from "../../../libraries/Constants.sol";
import {BasePreprocessor} from "./base/BasePreprocessor.sol";

/// @title Threshold
/// @notice A preprocessor that transforms a fixed-point measurement into a binary prediction.
/// @dev The measurement array should be of length 1 where:
///      measurement[0] = P(positive class)
/// @dev `measurementScale` is retained only to satisfy the IPreprocessor metadata getter
///      (`measurementScale()`); the threshold comparison is scale-relative and does not use it in
///      calcPrediction (THRESHOLD and measurement[0] are assumed to share the same scale).
contract Threshold is BasePreprocessor {
    /// @notice The threshold that determines if a measurement corresponds to a positive or negative prediction.
    /// @dev Should be scaled by `MEASUREMENT_SCALE`.
    uint256 public immutable THRESHOLD;

    /// @param threshold Should be scaled by `measurementScale`.
    constructor(uint256 measurementScale, uint256 threshold) BasePreprocessor(measurementScale, 1) {
        THRESHOLD = threshold;
    }

    /// @inheritdoc IPreprocessor
    function calcPrediction(uint256[] memory measurement) external view override returns (uint256) {
        if (measurement.length != MEASUREMENT_LENGTH) revert InvalidMeasurementLength();
        // measurements equal to threshold are classified as negative
        return measurement[0] > THRESHOLD ? WAD : 0;
    }
}
