// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { IPreprocessor } from "../../../interfaces/IPreprocessor.sol";

import { WAD } from "../../../libraries/Constants.sol";

import { BasePreprocessor } from "./base/BasePreprocessor.sol";

/// @title Argmax
/// @notice Returns the first index with the largest measurement, scaled by WAD.
/// @dev Supply at least two elements. If element zero wins, the classification is irrelevant and the call
/// reverts.
/// @dev measurementScale reports the units of the input. Scaling all inputs equally preserves their ranking.
contract Argmax is BasePreprocessor {
    /*//////////////////////////////////////////////////////////////////////////
                                   CONSTRUCTOR
    //////////////////////////////////////////////////////////////////////////*/

    /// @notice Sets the measurement scale.
    /// @param measurementScale The measurement value representing one before WAD normalization.
    constructor(uint256 measurementScale) BasePreprocessor(measurementScale, 0) { }

    /*//////////////////////////////////////////////////////////////////////////
                               COMPONENT INTERFACE
    //////////////////////////////////////////////////////////////////////////*/

    /// @inheritdoc IPreprocessor
    function calcPrediction(uint256[] memory measurement) external pure override returns (uint256) {
        uint256 len = measurement.length;
        require(len >= 2, InvalidMeasurementLength());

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
