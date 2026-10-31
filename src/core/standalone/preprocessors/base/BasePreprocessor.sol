// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { IPreprocessor } from "../../../../interfaces/IPreprocessor.sol";

import { WAD } from "../../../../libraries/Constants.sol";

/// @title BasePreprocessor
/// @notice A base preprocessor that contains common information for preprocessors.
abstract contract BasePreprocessor is IPreprocessor {
    uint256 internal constant _MAX_MEASUREMENT_SCALE = type(uint256).max / WAD;
    uint256 internal constant _MAX_MEASUREMENT = type(uint256).max / WAD;
    /// @dev The raw measurement value corresponding to one.
    uint256 internal immutable _MEASUREMENT_SCALE;
    /// @dev The expected measurement length; zero permits variable lengths.
    uint256 internal immutable _MEASUREMENT_LENGTH;

    /*//////////////////////////////////////////////////////////////////////////
                                   CONSTRUCTOR
    //////////////////////////////////////////////////////////////////////////*/

    /// @notice Initializes BasePreprocessor configuration.
    /// @param measurementScale_ The measurement value representing one before WAD normalization.
    /// @param measurementLength_ The expected array length; zero denotes a variable length.
    constructor(uint256 measurementScale_, uint256 measurementLength_) {
        require(measurementScale_ != 0 && measurementScale_ <= type(uint256).max / WAD, InvalidMeasurementScale());
        _MEASUREMENT_SCALE = measurementScale_;
        _MEASUREMENT_LENGTH = measurementLength_;
    }

    /*//////////////////////////////////////////////////////////////////////////
                               COMPONENT INTERFACE
    //////////////////////////////////////////////////////////////////////////*/

    /// @inheritdoc IPreprocessor
    function measurementScale() external view override returns (uint256) {
        return _MEASUREMENT_SCALE;
    }

    /// @inheritdoc IPreprocessor
    function measurementLength() external view override returns (uint256) {
        return _MEASUREMENT_LENGTH;
    }
}
