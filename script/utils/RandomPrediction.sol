// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { Vm } from "forge-std/Vm.sol";
import { FixedPointMathLib } from "solady/src/utils/FixedPointMathLib.sol";

import { WAD } from "../../src/libraries/Constants.sol";

/// @notice Draws a random probability for each class. The probabilities sum to WAD.
/// @param classCount The number of classes in the simulation. Must be at least one.
function randomPrediction(Vm vm, uint256 classCount) view returns (uint256[] memory prediction) {
    prediction = new uint256[](classCount);
    uint256 sum;
    for (uint256 i = 0; i < classCount; i++) {
        prediction[i] = vm.randomUint(1, WAD);
        sum += prediction[i];
    }

    // Give the last class the rounding remainder so the probabilities sum to WAD.
    uint256 normalizedSum;
    for (uint256 i = 0; i < classCount - 1; i++) {
        prediction[i] = FixedPointMathLib.mulDiv(prediction[i], WAD, sum);
        normalizedSum += prediction[i];
    }
    prediction[classCount - 1] = WAD - normalizedSum;
}
