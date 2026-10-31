// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { FixedPointMathLib } from "solady/src/utils/FixedPointMathLib.sol";
import { SafeCastLib } from "solady/src/utils/SafeCastLib.sol";

import { Bounded } from "../../../src/core/standalone/transforms/Bounded.sol";
import { EXP_OVERFLOW, EXP_UNDERFLOW, INT_WAD, WAD } from "../../../src/libraries/Constants.sol";
import { Test } from "forge-std/Test.sol";

contract BoundedTest is Test {
    using FixedPointMathLib for *;
    using SafeCastLib for *;

    uint256 public immutable LARGEST_MAX_INDEX = type(uint256).max / WAD;
    // Largest maxIndex whose reachable output still fits uint128: the reachable maximum is strictly below
    // maxIndex, so maxIndex == type(uint128).max always passes the constructor's reachable-output guard.
    uint256 public constant LARGEST_REACHABLE_MAX_INDEX = uint256(type(uint128).max);
    uint256 public immutable LARGEST_STEEPNESS = type(int256).max.toUint256();
    uint256 public constant MAX_ROUNDTRIP_MAX_INDEX = 1e38;

    function testFuzz_toIndex(uint256 minIndex, uint256 maxIndex, uint256 steepness, int256 zSpaceIndex) public {
        maxIndex = bound(maxIndex, 1, LARGEST_REACHABLE_MAX_INDEX);
        minIndex = bound(minIndex, 0, maxIndex - 1);
        steepness = bound(steepness, 1, LARGEST_STEEPNESS);

        uint256 absMaxZSpaceIndex = (type(int256).max / steepness.toInt256()).abs();
        vm.assume(zSpaceIndex.abs() < absMaxZSpaceIndex);

        Bounded transform = new Bounded(minIndex, maxIndex, steepness);

        int256 adjZ = zSpaceIndex.sMulWad(steepness.toInt256()).clamp(EXP_UNDERFLOW, EXP_OVERFLOW);
        uint256 sigmoid = INT_WAD.sDivWad(INT_WAD + (-adjZ).expWad()).toUint256();
        uint256 expectedIndex = minIndex + (maxIndex - minIndex).mulWad(sigmoid);
        uint256 index = transform.toIndex(zSpaceIndex);

        assertEq(index, expectedIndex);
        assertGe(index, minIndex);
        assertLe(index, maxIndex);
    }

    function testFuzz_toZSpace_RoundTrips(
        uint256 minIndex,
        uint256 maxIndex,
        uint256 steepness,
        int256 zSpaceIndex
    )
        public
    {
        maxIndex = bound(maxIndex, 3, MAX_ROUNDTRIP_MAX_INDEX);
        minIndex = bound(minIndex, 0, maxIndex - 2);
        steepness = bound(steepness, 1, LARGEST_STEEPNESS);
        zSpaceIndex = bound(zSpaceIndex, -5e18, 5e18);

        uint256 absMaxZSpaceIndex = (type(int256).max / steepness.toInt256()).abs();
        vm.assume(zSpaceIndex.abs() < absMaxZSpaceIndex);
        vm.assume(zSpaceIndex.abs() >= 1e12);
        int256 adjZ = zSpaceIndex.sMulWad(steepness.toInt256());
        vm.assume(adjZ > -10e18 && adjZ < 10e18);

        Bounded transform = new Bounded(minIndex, maxIndex, steepness);

        uint256 index = transform.toIndex(zSpaceIndex);
        vm.assume(index >= 10_000);
        vm.assume(index > minIndex && index < maxIndex);

        int256 roundTripZSpaceIndex = transform.toZSpace(index);
        assertApproxEqRel(transform.toIndex(roundTripZSpaceIndex), index, 0.0001e18);
    }

    function testFuzz_toZSpace_Reverts_OnBounds(
        uint256 minIndex,
        uint256 maxIndex,
        uint256 steepness,
        bool useMax
    )
        public
    {
        maxIndex = bound(maxIndex, 2, LARGEST_REACHABLE_MAX_INDEX);
        minIndex = bound(minIndex, 0, maxIndex - 1);
        steepness = bound(steepness, 1, LARGEST_STEEPNESS);

        Bounded transform = new Bounded(minIndex, maxIndex, steepness);

        vm.expectRevert(Bounded.InvalidIndex.selector);
        transform.toZSpace(useMax ? maxIndex : minIndex);
    }

    /// @dev A config whose reachable maximum over the safe z domain exceeds uint128 is rejected: perp
    /// accrual narrows the beacon index to uint128, so otherwise a single neutral update could snap
    /// the published index past the cast and brick every market action.
    function testFuzz_ReachableIndexOutOfRange(uint256 minIndex, uint256 maxIndex, uint256 steepness) public {
        minIndex = bound(minIndex, 0, LARGEST_REACHABLE_MAX_INDEX);
        // range >= 4 * uint128.max forces reachableMax = minIndex + range * sigmoid(EXP_OVERFLOW) above
        // uint128 (sigmoid(EXP_OVERFLOW) ~ 1 - 2e-9), independent of minIndex and steepness.
        maxIndex = bound(maxIndex, minIndex + 4 * LARGEST_REACHABLE_MAX_INDEX, LARGEST_MAX_INDEX);
        steepness = bound(steepness, 1, LARGEST_STEEPNESS);

        vm.expectRevert(Bounded.ReachableIndexOutOfRange.selector);
        new Bounded(minIndex, maxIndex, steepness);
    }

    /// @dev The reachable maximum is strictly below maxIndex, so maxIndex == uint128.max is accepted and
    /// every reachable output (toIndex saturates at EXP_OVERFLOW) fits uint128.
    function test_ReachableIndex_AcceptsAtUint128Boundary() public {
        Bounded transform = new Bounded(0, LARGEST_REACHABLE_MAX_INDEX, WAD);
        // 1e36 * WAD saturates the clamp at EXP_OVERFLOW, so toIndex returns the reachable maximum.
        assertLe(transform.toIndex(1e36), LARGEST_REACHABLE_MAX_INDEX, "reachable max fits uint128");
    }

    function testFuzz_MaxIndexTooLarge(uint256 minIndex, uint256 maxIndex, uint256 steepness) public {
        maxIndex = bound(maxIndex, LARGEST_MAX_INDEX + 1, type(uint256).max);
        minIndex = bound(minIndex, 0, maxIndex - 1);
        steepness = bound(steepness, 1, LARGEST_STEEPNESS);

        vm.expectRevert(Bounded.MaxIndexTooLarge.selector);
        new Bounded(minIndex, maxIndex, steepness);
    }

    function testFuzz_MinGreaterThanMax(uint256 minIndex, uint256 maxIndex, uint256 steepness) public {
        maxIndex = bound(maxIndex, 0, LARGEST_MAX_INDEX - 1);
        minIndex = bound(minIndex, maxIndex + 1, type(uint256).max);
        steepness = bound(steepness, 1, LARGEST_STEEPNESS);

        vm.expectRevert(Bounded.MinGreaterThanMax.selector);
        new Bounded(minIndex, maxIndex, steepness);
    }

    function testFuzz_InvalidSteepness(uint256 minIndex, uint256 maxIndex) public {
        maxIndex = bound(maxIndex, 1, LARGEST_MAX_INDEX);
        minIndex = bound(minIndex, 0, maxIndex - 1);

        vm.expectRevert(Bounded.InvalidSteepness.selector);
        new Bounded(minIndex, maxIndex, 0);
    }

    /// @dev The meaningful z domain is the sigmoid's saturation edge, scaling inversely with steepness.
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
