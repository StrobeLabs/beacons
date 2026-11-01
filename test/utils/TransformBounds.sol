// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { FixedPointMathLib } from "solady/src/utils/FixedPointMathLib.sol";
import { SafeCastLib } from "solady/src/utils/SafeCastLib.sol";
import { EXP_OVERFLOW, EXP_UNDERFLOW, WAD } from "src/libraries/Constants.sol";

// The bounded sigmoid stays below maxIndex, even when maxIndex is uint128.max.
uint256 constant LARGEST_REACHABLE_MAX_INDEX = uint256(type(uint128).max);

abstract contract UnboundedLimits {
    using FixedPointMathLib for *;
    using SafeCastLib for int256;

    // At the minimum exponent, this seed still produces a nonzero index.
    uint256 public immutable MIN_INITIAL_INDEX = WAD / EXP_UNDERFLOW.expWad().toUint256() + 1;
    // At the maximum exponent, this seed still produces an index that fits in uint128.
    uint256 public immutable MAX_INITIAL_INDEX = uint256(type(uint128).max).divWad(EXP_OVERFLOW.expWad().toUint256());
}
