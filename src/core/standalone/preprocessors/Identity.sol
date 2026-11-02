// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { FixedPointMathLib } from "solady/src/utils/FixedPointMathLib.sol";

import { IPreprocessor } from "../../../interfaces/IPreprocessor.sol";

import { BasePreprocessor } from "./base/BasePreprocessor.sol";

/// @title Identity
/// @notice Converts one measurement from its input scale to WAD.
contract Identity is BasePreprocessor {
    /*//////////////////////////////////////////////////////////////////////////
                                   CONSTRUCTOR
    //////////////////////////////////////////////////////////////////////////*/

    /// @notice Sets the input scale.
    /// @param measurementScale The measurement value representing one before WAD normalization.
    constructor(uint256 measurementScale) BasePreprocessor(measurementScale, 1) { }

    /*//////////////////////////////////////////////////////////////////////////
                               COMPONENT INTERFACE
    //////////////////////////////////////////////////////////////////////////*/

    /// @inheritdoc IPreprocessor
    function calcPrediction(uint256[] memory measurement) external view override returns (uint256) {
        require(measurement.length == _MEASUREMENT_LENGTH, InvalidMeasurementLength());

        uint256 m = measurement[0];
        require(m <= _MAX_MEASUREMENT, InvalidMeasurement());

        return FixedPointMathLib.divWad(measurement[0], _MEASUREMENT_SCALE);
    }
}
