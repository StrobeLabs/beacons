// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { Test } from "forge-std/Test.sol";
import { FixedPointMathLib } from "solady/src/utils/FixedPointMathLib.sol";
import { SafeCastLib } from "solady/src/utils/SafeCastLib.sol";
import { Unbounded } from "src/core/standalone/transforms/Unbounded.sol";
import { EXP_OVERFLOW, EXP_UNDERFLOW } from "src/libraries/Constants.sol";
import { UnboundedLimits } from "test/utils/TransformBounds.sol";

contract UnboundedFuzzTest is Test, UnboundedLimits {
    using FixedPointMathLib for *;
    using SafeCastLib for int256;

    function testFuzz_toIndex(uint256 initialIndex, int256 zSpaceIndex) public {
        initialIndex = bound(initialIndex, MIN_INITIAL_INDEX, MAX_INITIAL_INDEX);
        Unbounded transform = new Unbounded(initialIndex);

        zSpaceIndex = zSpaceIndex.clamp(EXP_UNDERFLOW, EXP_OVERFLOW);
        uint256 expectedIndex = initialIndex.mulWad(zSpaceIndex.expWad().toUint256());
        uint256 index = transform.toIndex(zSpaceIndex);

        assertEq(index, expectedIndex);
    }

    function testFuzz_toZSpace_RoundTrips(uint256 initialIndex, int256 zSpaceIndex) public {
        initialIndex = bound(initialIndex, MIN_INITIAL_INDEX, MAX_INITIAL_INDEX);
        Unbounded transform = new Unbounded(initialIndex);

        // Leave room at each endpoint for fixed-point rounding in the inverse transform.
        zSpaceIndex = bound(zSpaceIndex, EXP_UNDERFLOW + 1e18, EXP_OVERFLOW - 1e18);
        uint256 index = transform.toIndex(zSpaceIndex);
        vm.assume(index >= 10_000);

        int256 roundTripZSpaceIndex = transform.toZSpace(index);
        assertApproxEqRel(transform.toIndex(roundTripZSpaceIndex), index, 0.0001e18);
    }

    function testFuzz_toZSpace_Reverts_ZeroIndex(uint256 initialIndex) public {
        initialIndex = bound(initialIndex, MIN_INITIAL_INDEX, MAX_INITIAL_INDEX);
        Unbounded transform = new Unbounded(initialIndex);

        vm.expectRevert(Unbounded.InvalidIndex.selector);
        transform.toZSpace(0);
    }
}
