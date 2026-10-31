// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { FixedPointMathLib } from "solady/src/utils/FixedPointMathLib.sol";

import { IPreprocessor } from "../../../interfaces/IPreprocessor.sol";

import { BasePreprocessor } from "./base/BasePreprocessor.sol";

/// @title Identity
/// @notice A preprocessor that returns the measurement scaled by WAD.
/// @dev The measurement array should be of length 1 where:
/// measurement[0] = measurement scaled by `_MEASUREMENT_SCALE`
contract Identity is BasePreprocessor {
    /*//////////////////////////////////////////////////////////////////////////
                                   CONSTRUCTOR
    //////////////////////////////////////////////////////////////////////////*/

    /// @notice Initializes Identity configuration.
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
