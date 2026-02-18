// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import {IPreprocessor} from "../../../interfaces/IPreprocessor.sol";
import {WAD} from "../../../libraries/Constants.sol";
import {Base} from "./base/Base.sol";

/// @title Argmax
/// @notice A preprocessor that returns the index of the maximum measurement.
/// @dev The measurement array should be of length 3 where:
///      measurement[0] = P(irrelevant class)
///      measurement[1] = P(positive class)
///      measurement[2] = P(negative class)
contract Argmax is Base {
    uint256 private constant TWO_WAD = 2 * WAD;

    constructor(uint256 measurementScale) Base(measurementScale, 3) {}

    /// @inheritdoc IPreprocessor
    function calcPrediction(uint256[] memory measurement) external view returns (uint256) {
        if (measurement.length != MEASUREMENT_LENGTH) revert InvalidMeasurementLength();

        uint256 m0 = measurement[0];
        uint256 m1 = measurement[1];
        uint256 m2 = measurement[2];

        // in ties, we favor the irrelevant class, then positive, then negative
        if (m0 >= m1 && m0 >= m2) return 0;
        if (m1 >= m2) return WAD;
        return TWO_WAD;
    }
}
