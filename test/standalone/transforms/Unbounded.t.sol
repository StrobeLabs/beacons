// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import {FixedPointMathLib} from "@solady/src/utils/FixedPointMathLib.sol";
import {SafeCastLib} from "@solady/src/utils/SafeCastLib.sol";

import {Unbounded} from "../../../src/core/standalone/transforms/Unbounded.sol";
import {EXP_OVERFLOW, EXP_UNDERFLOW, WAD} from "../../../src/libraries/Constants.sol";
import {Test} from "forge-std/Test.sol";

contract UnboundedTest is Test {
    using FixedPointMathLib for *;
    using SafeCastLib for int256;

    // smallest initial index whose minimum reachable output (initialIndex * e^EXP_UNDERFLOW) is nonzero
    uint256 public immutable MIN_INITIAL_INDEX = WAD / EXP_UNDERFLOW.expWad().toUint256() + 1;
    // largest initial index whose maximum reachable output (initialIndex * e^EXP_OVERFLOW) fits uint128
    uint256 public immutable MAX_INITIAL_INDEX = uint256(type(uint128).max).divWad(EXP_OVERFLOW.expWad().toUint256());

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

        // stay strictly inside the exp-safe range so the round-tripped z does not land marginally
        // outside it (toIndex now reverts out of range instead of clamping)
        zSpaceIndex = bound(zSpaceIndex, EXP_UNDERFLOW + 1e18, EXP_OVERFLOW - 1e18);
        uint256 index = transform.toIndex(zSpaceIndex);
        vm.assume(index >= 10_000);

        int256 roundTripZSpaceIndex = transform.toZSpace(index);
        assertApproxEqRel(transform.toIndex(roundTripZSpaceIndex), index, 0.0001e18);
    }

    function test_Reverts_ZeroInitialIndex() public {
        vm.expectRevert(Unbounded.InvalidInitialIndex.selector);
        new Unbounded(0);
    }

    function testFuzz_toZSpace_Reverts_ZeroIndex(uint256 initialIndex) public {
        initialIndex = bound(initialIndex, MIN_INITIAL_INDEX, MAX_INITIAL_INDEX);
        Unbounded transform = new Unbounded(initialIndex);

        vm.expectRevert(Unbounded.InvalidIndex.selector);
        transform.toZSpace(0);
    }

    /// @dev L-13: out-of-range z reverts (no silent saturation), and the inclusive bounds are accepted.
    function test_toIndex_Reverts_AboveExpOverflow() public {
        Unbounded transform = new Unbounded(WAD);
        vm.expectRevert(Unbounded.ZSpaceOutOfRange.selector);
        transform.toIndex(EXP_OVERFLOW + 1);
    }

    function test_toIndex_Reverts_BelowExpUnderflow() public {
        Unbounded transform = new Unbounded(WAD);
        vm.expectRevert(Unbounded.ZSpaceOutOfRange.selector);
        transform.toIndex(EXP_UNDERFLOW - 1);
    }

    function test_toIndex_AcceptsInclusiveBounds() public {
        Unbounded transform = new Unbounded(WAD);
        transform.toIndex(EXP_OVERFLOW); // no revert at the inclusive boundary
        transform.toIndex(EXP_UNDERFLOW);
    }

    /// @dev The meaningful z domain is the safe exponentiation range; toIndex reverts outside it.
    function test_zBounds_IsSafeExpRange() public {
        (int256 minZ, int256 maxZ) = new Unbounded(WAD).zBounds();
        assertEq(minZ, EXP_UNDERFLOW);
        assertEq(maxZ, EXP_OVERFLOW);
    }

    /// @dev An initial index whose minimum reachable output rounds to zero is rejected: the transform
    ///      would publish 0 while toZSpace(0) reverts, breaking invertibility.
    function test_Constructor_RevertsWhenMinOutputRoundsToZero() public {
        new Unbounded(MIN_INITIAL_INDEX); // boundary accepted
        vm.expectRevert(Unbounded.InvalidInitialIndex.selector);
        new Unbounded(MIN_INITIAL_INDEX - 1);
    }

    /// @dev An initial index whose maximum reachable output exceeds uint128 is rejected: consumers that
    ///      narrow the index (perp accrual casts to uint128) would revert on every action.
    function test_Constructor_RevertsWhenMaxOutputExceedsUint128() public {
        Unbounded transform = new Unbounded(MAX_INITIAL_INDEX); // boundary accepted
        assertLe(transform.toIndex(EXP_OVERFLOW), type(uint128).max, "max reachable output fits uint128");
        vm.expectRevert(Unbounded.InvalidInitialIndex.selector);
        new Unbounded(MAX_INITIAL_INDEX + 1e10);
    }
}
