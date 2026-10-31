// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { IPreprocessor } from "../../../interfaces/IPreprocessor.sol";

import { WAD } from "../../../libraries/Constants.sol";

import { BasePreprocessor } from "./base/BasePreprocessor.sol";

/// @title Argmax
/// @notice A preprocessor that returns the index of the largest element in the measurement array scaled by WAD.
/// @dev The measurement array should be at least 2 elements long. If the element in 0th index is the largest, reverts.
/// @dev `measurementScale` is retained only to satisfy the IPreprocessor metadata getter
/// (`measurementScale()`); argmax is scale-invariant and does not use it in calcPrediction.
contract Argmax is BasePreprocessor {
    /*//////////////////////////////////////////////////////////////////////////
                                   CONSTRUCTOR
    //////////////////////////////////////////////////////////////////////////*/

    /// @notice Initializes Argmax configuration.
    /// @param measurementScale The measurement value representing one before WAD normalization.
    constructor(uint256 measurementScale) BasePreprocessor(measurementScale, 0) { }

    /*//////////////////////////////////////////////////////////////////////////
                               COMPONENT INTERFACE
    //////////////////////////////////////////////////////////////////////////*/

    /// @inheritdoc IPreprocessor
    function calcPrediction(uint256[] memory measurement) external pure override returns (uint256) {
        uint256 len = measurement.length;
        require(len >= 2, InvalidMeasurementLength());

        // if there are ties, first index is returned
        uint256 largestM;
        uint256 largestIndex;
        for (uint256 i; i < len; i++) {
            uint256 m = measurement[i];
            if (m > largestM) (largestM, largestIndex) = (m, i);
        }

        require(largestIndex != 0, IrrelevantClassification());
        return largestIndex * WAD;
    }
}
