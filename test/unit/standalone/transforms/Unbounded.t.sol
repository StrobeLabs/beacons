// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { Test } from "forge-std/Test.sol";
import { Unbounded } from "src/core/standalone/transforms/Unbounded.sol";
import { EXP_OVERFLOW, EXP_UNDERFLOW, WAD } from "src/libraries/Constants.sol";
import { UnboundedLimits } from "test/utils/TransformBounds.sol";

contract UnboundedTest is Test, UnboundedLimits {
    function test_Reverts_ZeroInitialIndex() public {
        vm.expectRevert(Unbounded.InvalidInitialIndex.selector);
        new Unbounded(0);
    }

    /// @dev Both exponent bounds are valid. Inputs beyond either bound revert.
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

    function test_zBounds_IsSafeExpRange() public {
        (int256 minZ, int256 maxZ) = new Unbounded(WAD).zBounds();
        assertEq(minZ, EXP_UNDERFLOW);
        assertEq(maxZ, EXP_OVERFLOW);
    }

    /// @dev A zero minimum index has no logarithmic inverse.
    function test_Constructor_RevertsWhenMinOutputRoundsToZero() public {
        new Unbounded(MIN_INITIAL_INDEX); // boundary accepted
        vm.expectRevert(Unbounded.InvalidInitialIndex.selector);
        new Unbounded(MIN_INITIAL_INDEX - 1);
    }

    /// @dev The largest reachable index must fit the uint128 value used by Perp accrual.
    function test_Constructor_RevertsWhenMaxOutputExceedsUint128() public {
        Unbounded transform = new Unbounded(MAX_INITIAL_INDEX); // boundary accepted
        assertLe(transform.toIndex(EXP_OVERFLOW), type(uint128).max, "max reachable output fits uint128");
        vm.expectRevert(Unbounded.InvalidInitialIndex.selector);
        new Unbounded(MAX_INITIAL_INDEX + 1e10);
    }
}
