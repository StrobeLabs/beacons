// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { Test } from "forge-std/Test.sol";
import { Bounded } from "src/core/standalone/transforms/Bounded.sol";
import { EXP_OVERFLOW, EXP_UNDERFLOW, WAD } from "src/libraries/Constants.sol";
import { LARGEST_REACHABLE_MAX_INDEX } from "test/utils/TransformBounds.sol";

contract BoundedTest is Test {
    /// @dev With maxIndex at the uint128 limit, the transform accepts the range and its maximum output fits.
    function test_ReachableIndex_AcceptsAtUint128Boundary() public {
        Bounded transform = new Bounded(0, LARGEST_REACHABLE_MAX_INDEX, WAD);
        // This input reaches the sigmoid limit.
        assertLe(transform.toIndex(1e36), LARGEST_REACHABLE_MAX_INDEX, "reachable max fits uint128");
    }

    /// @dev Doubling steepness halves the z range before the sigmoid saturates.
    function test_zBounds_ScalesInverselyWithSteepness() public {
        (int256 minZ, int256 maxZ) = new Bounded(0, 100e18, WAD).zBounds();
        assertEq(minZ, EXP_UNDERFLOW);
        assertEq(maxZ, EXP_OVERFLOW);

        (minZ, maxZ) = new Bounded(0, 100e18, 2e18).zBounds();
        assertEq(minZ, EXP_UNDERFLOW / 2);
        assertEq(maxZ, EXP_OVERFLOW / 2);

        (minZ, maxZ) = new Bounded(0, 100e18, 0.5e18).zBounds();
        assertEq(minZ, EXP_UNDERFLOW * 2);
        assertEq(maxZ, EXP_OVERFLOW * 2);
    }
}
