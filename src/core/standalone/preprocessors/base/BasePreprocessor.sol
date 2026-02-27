// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import {IPreprocessor} from "../../../../interfaces/IPreprocessor.sol";
import {WAD} from "../../../../libraries/Constants.sol";

/// @title BasePreprocessor
/// @notice A base preprocessor that contains common information for preprocessors.
abstract contract BasePreprocessor is IPreprocessor {
    uint256 internal constant MAX_MEASUREMENT_SCALE = type(uint256).max / WAD;
    uint256 internal constant MAX_MEASUREMENT = type(uint256).max / WAD;
    uint256 internal immutable MEASUREMENT_SCALE;
    uint256 internal immutable MEASUREMENT_LENGTH;

    constructor(uint256 _measurementScale, uint256 _measurementLength) {
        if (_measurementScale == 0 || _measurementScale > type(uint256).max / WAD) revert InvalidMeasurementScale();
        MEASUREMENT_SCALE = _measurementScale;
        MEASUREMENT_LENGTH = _measurementLength;
    }

    /// @inheritdoc IPreprocessor
    function measurementScale() external view returns (uint256) {
        return MEASUREMENT_SCALE;
    }

    /// @inheritdoc IPreprocessor
    function measurementLength() external view returns (uint256) {
        return MEASUREMENT_LENGTH;
    }
}
