// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import {Unbounded} from "../../../src/core/standalone/transforms/Unbounded.sol";
import {EXP_OVERFLOW, EXP_UNDERFLOW} from "../../../src/libraries/Constants.sol";
import {Test} from "forge-std/Test.sol";
import {FixedPointMathLib} from "solady/utils/FixedPointMathLib.sol";
import {SafeCastLib} from "solady/utils/SafeCastLib.sol";

contract UnboundedTest is Test {
    using FixedPointMathLib for *;
    using SafeCastLib for int256;

    uint256 public immutable MAX_INITIAL_INDEX = type(uint256).max / EXP_OVERFLOW.expWad().toUint256();

    function testFuzz_toIndex(uint256 initialIndex, int256 zSpaceIndex) public {
        initialIndex = bound(initialIndex, 1, MAX_INITIAL_INDEX);
        Unbounded transform = new Unbounded(initialIndex);

        zSpaceIndex = zSpaceIndex.clamp(EXP_UNDERFLOW, EXP_OVERFLOW);
        uint256 expectedIndex = initialIndex.mulWad(zSpaceIndex.expWad().toUint256());
        uint256 index = transform.toIndex(zSpaceIndex);

        assertEq(index, expectedIndex);
    }

    function testFuzz_toZSpace_RoundTrips(uint256 initialIndex, int256 zSpaceIndex) public {
        initialIndex = bound(initialIndex, 1, MAX_INITIAL_INDEX);
        Unbounded transform = new Unbounded(initialIndex);

        zSpaceIndex = zSpaceIndex.clamp(EXP_UNDERFLOW, EXP_OVERFLOW);
        uint256 index = transform.toIndex(zSpaceIndex);
        vm.assume(index > 0);

        int256 roundTripZSpaceIndex = transform.toZSpace(index);
        assertApproxEqAbs(transform.toIndex(roundTripZSpaceIndex), index, index / 1e9 + 1);
    }

    function test_Reverts_ZeroInitialIndex() public {
        vm.expectRevert(Unbounded.InvalidInitialIndex.selector);
        new Unbounded(0);
    }

    function testFuzz_toZSpace_Reverts_ZeroIndex(uint256 initialIndex) public {
        initialIndex = bound(initialIndex, 1, MAX_INITIAL_INDEX);
        Unbounded transform = new Unbounded(initialIndex);

        vm.expectRevert(Unbounded.InvalidIndex.selector);
        transform.toZSpace(0);
    }
}
