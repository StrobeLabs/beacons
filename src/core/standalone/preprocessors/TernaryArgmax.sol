// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import {IPreprocessor} from "../../../interfaces/IPreprocessor.sol";
import {Base} from "./base/Base.sol";
import {FixedPointMathLib} from "solady/utils/FixedPointMathLib.sol";

/// @title TernaryArgmax
/// @notice A preprocessor that returns the dominant non-irrelevant class measurement scaled by WAD. Reverts if the
///         irrelevant class has the highest value.
/// @dev The measurement array should be of length 3 where:
///      measurement[0] = P(irrelevant class)
///      measurement[1] = P(positive class)
///      measurement[2] = P(negative class)
contract TernaryArgmax is Base {
    using FixedPointMathLib for uint256;

    constructor(uint256 measurementScale) Base(measurementScale, 3) {}

    /// @inheritdoc IPreprocessor
    function calcPrediction(uint256[] memory measurement) external view returns (uint256) {
        if (measurement.length != MEASUREMENT_LENGTH) revert InvalidMeasurementLength();

        uint256 m0 = measurement[0];
        uint256 m1 = measurement[1];
        uint256 m2 = measurement[2];

        uint256 maxRelevant = FixedPointMathLib.max(m1, m2);
        if (maxRelevant > MAX_MEASUREMENT) revert InvalidMeasurement();

        // in ties with irrelevant class, we revert
        if (m0 >= maxRelevant) revert IrrelevantClassification();
        return maxRelevant.divWad(MEASUREMENT_SCALE);
    }
}
