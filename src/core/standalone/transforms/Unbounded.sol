// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import {ITransform} from "../../../interfaces/ITransform.sol";
import {EXP_OVERFLOW, EXP_UNDERFLOW} from "../../../libraries/Constants.sol";
import {FixedPointMathLib} from "solady/utils/FixedPointMathLib.sol";
import {SafeCastLib} from "solady/utils/SafeCastLib.sol";

/// @title Unbounded
/// @notice A transform that calculates an unbounded index value from a z-space index.
contract Unbounded is ITransform {
    using FixedPointMathLib for *;
    using SafeCastLib for int256;

    /// @notice The initial index value.
    uint256 public immutable INITIAL_INDEX;

    /// @dev The initial index should be the same as the initial index of the beacon.
    constructor(uint256 initialIndex) {
        INITIAL_INDEX = initialIndex;
    }

    /// @inheritdoc ITransform
    function toIndex(int256 zSpaceIndex) external view returns (uint256) {
        zSpaceIndex = zSpaceIndex.clamp(EXP_UNDERFLOW, EXP_OVERFLOW);
        // index = initialIndex * e^z
        return INITIAL_INDEX.mulWad(zSpaceIndex.expWad().toUint256());
    }
}
