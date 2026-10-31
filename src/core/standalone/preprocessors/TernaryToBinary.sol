// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { FixedPointMathLib } from "solady/src/utils/FixedPointMathLib.sol";

import { IPreprocessor } from "../../../interfaces/IPreprocessor.sol";

import { BasePreprocessor } from "./base/BasePreprocessor.sol";

/// @title TernaryToBinary
/// @notice A preprocessor that converts three separate predictions into a single one scaled by WAD. Reverts as
/// irrelevant unless the relevant classification (pPos + pNeg) exceeds the irrelevant classification by
/// more than the threshold.
/// @dev The measurement array should be of length 3 where:
/// measurement[0] = P(irrelevant class) [0-1 scaled by `_MEASUREMENT_SCALE`]
/// measurement[1] = P(positive class) [0-1 scaled by `_MEASUREMENT_SCALE`]
/// measurement[2] = P(negative class) [0-1 scaled by `_MEASUREMENT_SCALE`]
contract TernaryToBinary is BasePreprocessor {
    using FixedPointMathLib for uint256;

    /// @notice Thrown when threshold > measurementScale.
    error InvalidThreshold();

    /// @notice Thrown when the relevant classification (pPos + pNeg) == 0.
    error ZeroRelevantClassification();

    /// @notice The margin by which the relevant classification must exceed the irrelevant classification to be
    /// accepted as relevant.
    /// @dev Should be scaled by `_MEASUREMENT_SCALE`.
    uint256 public immutable THRESHOLD;

    /*//////////////////////////////////////////////////////////////////////////
                                   CONSTRUCTOR
    //////////////////////////////////////////////////////////////////////////*/

    /// @notice Initializes TernaryToBinary configuration.
    /// @param measurementScale The measurement value representing one before WAD normalization.
    /// @param threshold The classification threshold, using the measurement scale.
    constructor(uint256 measurementScale, uint256 threshold) BasePreprocessor(measurementScale, 3) {
        require(threshold <= measurementScale, InvalidThreshold());
        THRESHOLD = threshold;
    }

    /*//////////////////////////////////////////////////////////////////////////
                               COMPONENT INTERFACE
    //////////////////////////////////////////////////////////////////////////*/

    /// @inheritdoc IPreprocessor
    function calcPrediction(uint256[] memory measurement) external view override returns (uint256) {
        require(measurement.length == _MEASUREMENT_LENGTH, InvalidMeasurementLength());

        (uint256 irr, uint256 pos, uint256 neg) = (measurement[0], measurement[1], measurement[2]);
        // revert if any probability is greater than 1
        require(
            irr <= _MEASUREMENT_SCALE && pos <= _MEASUREMENT_SCALE && neg <= _MEASUREMENT_SCALE, InvalidMeasurement()
        );

        uint256 rel = pos + neg;
        require(rel != 0, ZeroRelevantClassification());
        // Relevance margin: the observation is relevant only if the relevant mass exceeds the irrelevant mass
        // by more than the threshold. A tie (rel == irr + THRESHOLD) is treated as irrelevant.
        require(rel > irr + THRESHOLD, IrrelevantClassification());
        return pos.divWad(rel);
    }
}
