// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import {IPreprocessor} from "../../../interfaces/IPreprocessor.sol";
import {WAD} from "../../../libraries/Constants.sol";
import {Base} from "./base/Base.sol";

/// @title TernaryArgmax
/// @notice A preprocessor that returns the dominant non-irrelevant class measurement scaled by WAD. Reverts if the
///         irrelevant class has the highest value.
/// @dev The measurement array should be of length 3 where:
///      measurement[0] = P(irrelevant class)
///      measurement[1] = P(positive class)
///      measurement[2] = P(negative class)
contract TernaryArgmax is Base {
    constructor(uint256 measurementScale) Base(measurementScale, 3) {}

    /// @inheritdoc IPreprocessor
    function calcPrediction(uint256[] memory measurement) external view returns (uint256 prediction) {
        if (measurement.length != MEASUREMENT_LENGTH) revert InvalidMeasurementLength();

        uint256 m0 = measurement[0];
        uint256 m1 = measurement[1];
        uint256 m2 = measurement[2];

        // in ties, we favor the irrelevant class, then positive/negative
        prediction = FixedPointMathLib.max(m1, m2).divWad(MEASUREMENT_SCALE);
        if (m0 >= prediction) revert IrrelevantClassification();
    }
}
