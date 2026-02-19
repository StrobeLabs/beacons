// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import {IPreprocessor} from "../../../interfaces/IPreprocessor.sol";
import {WAD} from "../../../libraries/Constants.sol";
import {Base} from "./base/Base.sol";
import {FixedPointMathLib} from "solady/utils/FixedPointMathLib.sol";

/// @title TernaryToBinary
/// @notice A preprocessor that converts three seperate predictions into a single one scaled by WAD. Reverts if the
///         irrelevant classification exceeds the relevant classification by at least the threshold.
/// @dev The measurement array should be of length 3 where:
///      measurement[0] = P(irrelevant class) [0-1 scaled by `MEASUREMENT_SCALE`]
///      measurement[1] = P(positive class) [0-1 scaled by `MEASUREMENT_SCALE`]
///      measurement[2] = P(negative class) [0-1 scaled by `MEASUREMENT_SCALE`]
contract TernaryToBinary is Base {
    using FixedPointMathLib for uint256;

    /// @notice Thrown when the threshold is greater than the measurement scale.
    error InvalidThreshold();

    /// @notice Thrown when the relevant classification (pPos + pNeg) == 0.
    error ZeroRelevantClassification();

    /// @notice The threshold that the irrelevant classification must exceed the relevant classification by to revert.
    /// @dev Should be scaled by `MEASUREMENT_SCALE`.
    uint256 public immutable THRESHOLD;

    constructor(uint256 measurementScale, uint256 threshold) Base(measurementScale, 3) {
        if (threshold > MEASUREMENT_SCALE) revert InvalidThreshold();
        THRESHOLD = threshold;
    }

    /// @inheritdoc IPreprocessor
    function calcPrediction(uint256[] memory measurement) external view returns (uint256) {
        if (measurement.length != MEASUREMENT_LENGTH) revert InvalidMeasurementLength();

        (uint256 irr, uint256 pos, uint256 neg) = (measurement[0], measurement[1], measurement[2]);
        // revert if any probability is greater than 1
        if (irr > MEASUREMENT_SCALE || pos > MEASUREMENT_SCALE || neg > MEASUREMENT_SCALE) revert InvalidMeasurement();

        uint256 rel = pos + neg;
        // in a tie (if the irrelevant classification equals the relevant classification + threshold), we do not revert
        if (irr > rel + THRESHOLD) revert IrrelevantClassification();

        if (rel == 0) revert ZeroRelevantClassification();
        else return pos.divWad(rel);
    }
}
