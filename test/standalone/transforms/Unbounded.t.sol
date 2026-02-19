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
        initialIndex = bound(initialIndex, 0, MAX_INITIAL_INDEX);
        Unbounded transform = new Unbounded(initialIndex);

        zSpaceIndex = zSpaceIndex.clamp(EXP_UNDERFLOW, EXP_OVERFLOW);
        uint256 expectedIndex = initialIndex.mulWad(zSpaceIndex.expWad().toUint256());
        uint256 index = transform.toIndex(zSpaceIndex);

        assertEq(index, expectedIndex);
    }
}
