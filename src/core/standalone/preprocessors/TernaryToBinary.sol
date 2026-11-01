// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { FixedPointMathLib } from "solady/src/utils/FixedPointMathLib.sol";

import { IPreprocessor } from "../../../interfaces/IPreprocessor.sol";

import { BasePreprocessor } from "./base/BasePreprocessor.sol";

/// @title TernaryToBinary
/// @notice Returns the positive share of the relevant probability, in WAD. The sum of positive and negative
/// probabilities must exceed the irrelevant probability by more than THRESHOLD.
/// @dev Supply the irrelevant, positive, and negative probabilities in that order. Each must be between zero
/// and measurementScale, inclusive.
contract TernaryToBinary is BasePreprocessor {
    using FixedPointMathLib for uint256;

    /// @notice Thrown when threshold > measurementScale.
    error InvalidThreshold();

    /// @notice Both relevant probabilities are zero.
    error ZeroRelevantClassification();

    /// @notice Minimum margin above the irrelevant probability, in measurement units. A tie at the margin
    /// reverts.
    uint256 public immutable THRESHOLD;

    /*//////////////////////////////////////////////////////////////////////////
                                   CONSTRUCTOR
    //////////////////////////////////////////////////////////////////////////*/

    /// @notice Sets the input scale and relevance margin.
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
        require(
            irr <= _MEASUREMENT_SCALE && pos <= _MEASUREMENT_SCALE && neg <= _MEASUREMENT_SCALE, InvalidMeasurement()
        );

        uint256 rel = pos + neg;
        require(rel != 0, ZeroRelevantClassification());
        require(rel > irr + THRESHOLD, IrrelevantClassification());
        return pos.divWad(rel);
    }
}
