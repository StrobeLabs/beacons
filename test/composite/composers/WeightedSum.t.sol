// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { WeightedSum } from "../../../src/core/composite/composers/WeightedSum.sol";
import { WAD } from "../../../src/libraries/Constants.sol";
import { Test } from "forge-std/Test.sol";

/// @notice L-10: compose() must accumulate the unscaled numerator and divide once, bounding rounding
/// error to <= 1 wei (the old per-term mulWad truncated each iteration, accumulating up to N-1 wei).
contract WeightedSumTest is Test {
    function test_Compose_DividesOnceMatchingExactNumerator() public {
        uint256 n = 5;
        uint256[] memory weights = new uint256[](n);
        uint256[] memory indices = new uint256[](n);
        uint256 exactNumerator;
        for (uint256 i = 0; i < n; i++) {
            // (WAD-1)*(WAD+1) = WAD^2 - 1, whose remainder mod WAD is WAD-1, so per-term mulWad would
            // truncate ~1 wei per term => the old loop would be (n-1)=4 wei below the exact result.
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
