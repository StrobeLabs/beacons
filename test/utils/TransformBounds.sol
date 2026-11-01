// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { FixedPointMathLib } from "solady/src/utils/FixedPointMathLib.sol";
import { SafeCastLib } from "solady/src/utils/SafeCastLib.sol";
import { EXP_OVERFLOW, EXP_UNDERFLOW, WAD } from "src/libraries/Constants.sol";

// Setting maxIndex to the uint128 limit keeps the entire bounded sigmoid below that limit.
uint256 constant LARGEST_REACHABLE_MAX_INDEX = uint256(type(uint128).max);

abstract contract UnboundedLimits {
    using FixedPointMathLib for *;
    using SafeCastLib for int256;

    // smallest initial index whose minimum reachable output (initialIndex * e^EXP_UNDERFLOW) is nonzero
    uint256 public immutable MIN_INITIAL_INDEX = WAD / EXP_UNDERFLOW.expWad().toUint256() + 1;
    // largest initial index whose maximum reachable output (initialIndex * e^EXP_OVERFLOW) fits uint128
    uint256 public immutable MAX_INITIAL_INDEX = uint256(type(uint128).max).divWad(EXP_OVERFLOW.expWad().toUint256());
}
