// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import {EXP_OVERFLOW, EXP_UNDERFLOW, WAD} from "./Constants.sol";
import {FixedPointMathLib} from "@solady/src/utils/FixedPointMathLib.sol";

/// @title Softmax
/// @notice Library for computing softmax with numerical stability
/// @dev Uses max-subtraction trick to prevent overflow: softmax(z) = softmax(z - max(z))
library Softmax {
    using FixedPointMathLib for int256;

    /// @notice Computes softmax over an array of values with numerical stability
    /// @param zValues Array of z-values (signed, WAD scale)
    /// @return result Array of softmax outputs (unsigned, WAD scale, sum = WAD)
    function compute(int256[] memory zValues) internal pure returns (uint256[] memory result) {
        uint256 n = zValues.length;
        result = new uint256[](n);

        if (n == 0) return result;

        // Find max for numerical stability
        int256 maxZ = zValues[0];
        for (uint256 i = 1; i < n; i++) {
            if (zValues[i] > maxZ) maxZ = zValues[i];
        }

        // Compute exp(z - maxZ) for each value and sum
        uint256 expSum = 0;
        uint256[] memory expValues = new uint256[](n);

        for (uint256 i = 0; i < n; i++) {
            int256 shifted = zValues[i] - maxZ;

            // Clamp to prevent overflow/underflow in expWad
            if (shifted < EXP_UNDERFLOW) shifted = EXP_UNDERFLOW;
            else if (shifted > EXP_OVERFLOW) shifted = EXP_OVERFLOW;

            expValues[i] = uint256(shifted.expWad());
            expSum += expValues[i];
        }

        // Normalize by sum to get probabilities
        if (expSum == 0) {
            // Edge case: all values underflowed, return uniform distribution
            uint256 uniform = WAD / n;
            for (uint256 i = 0; i < n; i++) {
                result[i] = uniform;
            }
            // Add remainder to first element to ensure sum = WAD
            result[0] += WAD - (uniform * n);
        } else {
            // Standard normalization
            uint256 remainder = WAD;
            for (uint256 i = 0; i < n - 1; i++) {
                result[i] = FixedPointMathLib.mulDiv(expValues[i], WAD, expSum);
                remainder -= result[i];
            }
            // Last element gets remainder to ensure exact sum = WAD
            result[n - 1] = remainder;
        }

        return result;
    }

    /// @notice Finds the index of the maximum value in an array
    /// @param values Array of values to search
    /// @return maxIndex Index of the maximum value
    function argmax(uint256[] memory values) internal pure returns (uint256 maxIndex) {
        require(values.length > 0, "Empty array");
        maxIndex = 0;
        uint256 maxVal = values[0];
        for (uint256 i = 1; i < values.length; i++) {
            if (values[i] > maxVal) {
                maxVal = values[i];
                maxIndex = i;
            }
        }
    }
}
