// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { WeightedSum } from "../../../src/core/composite/composers/WeightedSum.sol";
import { WAD } from "../../../src/libraries/Constants.sol";
import { Test } from "forge-std/Test.sol";

/// @notice The weighted sum rounds down once after adding all products.
contract WeightedSumTest is Test {
    function test_Compose_DividesOnceMatchingExactNumerator() public {
        uint256 n = 5;
        uint256[] memory weights = new uint256[](n);
        uint256[] memory indices = new uint256[](n);
        uint256 exactNumerator;
        for (uint256 i = 0; i < n; i++) {
            // Each product leaves a remainder of WAD - 1. Rounding each of the five terms would lose four units.
            weights[i] = WAD - 1;
            indices[i] = WAD + 1;
            exactNumerator += weights[i] * indices[i];
        }
        WeightedSum composer = new WeightedSum(weights);

        assertEq(composer.compose(indices), exactNumerator / WAD);
    }

    function test_Compose_RevertsOnLengthMismatch() public {
        uint256[] memory weights = new uint256[](2);
        WeightedSum composer = new WeightedSum(weights);

        uint256[] memory indices = new uint256[](3);
        vm.expectRevert(WeightedSum.InvalidIndexLength.selector);
        composer.compose(indices);
    }
}
