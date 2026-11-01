// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { IPreprocessor } from "../../../interfaces/IPreprocessor.sol";

import { WAD } from "../../../libraries/Constants.sol";

import { BasePreprocessor } from "./base/BasePreprocessor.sol";

/// @title Threshold
/// @notice Returns WAD if the measurement exceeds the threshold and zero otherwise.
/// @dev Supply one measurement in the same units as the threshold.
/// @dev measurementScale records the units. The comparison uses the raw input.
contract Threshold is BasePreprocessor {
    /// @notice Classification threshold in measurement units.
    uint256 public immutable THRESHOLD;

    /*//////////////////////////////////////////////////////////////////////////
                                   CONSTRUCTOR
    //////////////////////////////////////////////////////////////////////////*/

    /// @notice Sets the input scale and threshold.
    /// @param measurementScale The measurement value representing one before WAD normalization.
    /// @param threshold The classification threshold, using the measurement scale.
    constructor(uint256 measurementScale, uint256 threshold) BasePreprocessor(measurementScale, 1) {
        THRESHOLD = threshold;
    }

    /*//////////////////////////////////////////////////////////////////////////
                               COMPONENT INTERFACE
    //////////////////////////////////////////////////////////////////////////*/

    /// @inheritdoc IPreprocessor
    function calcPrediction(uint256[] memory measurement) external view override returns (uint256) {
        require(measurement.length == _MEASUREMENT_LENGTH, InvalidMeasurementLength());
        return measurement[0] > THRESHOLD ? WAD : 0;
    }
}
