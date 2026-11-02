// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { Test } from "forge-std/Test.sol";
import { FixedPointMathLib } from "solady/src/utils/FixedPointMathLib.sol";
import { SafeCastLib } from "solady/src/utils/SafeCastLib.sol";
import { EXP_OVERFLOW, EXP_UNDERFLOW, WAD } from "src/libraries/Constants.sol";
import { ECDSAVerifier } from "src/verifiers/ECDSA/ECDSAVerifier.sol";

abstract contract BaseTest is Test {
    using FixedPointMathLib for *;
    using SafeCastLib for int256;

    /*//////////////////////////////////////////////////////////////////////////
                                     CONSTANTS
    //////////////////////////////////////////////////////////////////////////*/

    // Use a literal timestamp. The IR optimizer can defer a block.timestamp read until after vm.warp.
    uint256 internal constant START_TIME = 1_000_000;

    // These mirror the limits in BasePreprocessor.
    uint256 internal constant MAX_MEASUREMENT_SCALE = type(uint256).max / WAD;
    uint256 internal constant MAX_MEASUREMENT = type(uint256).max / WAD;

    // The bounded sigmoid stays below maxIndex, even when maxIndex is uint128.max.
    uint256 internal constant LARGEST_REACHABLE_MAX_INDEX = uint256(type(uint128).max);

    /*//////////////////////////////////////////////////////////////////////////
                                     IMMUTABLES
    //////////////////////////////////////////////////////////////////////////*/

    // At the minimum exponent, this seed still produces a nonzero index.
    uint256 internal immutable MIN_INITIAL_INDEX = WAD / EXP_UNDERFLOW.expWad().toUint256() + 1;
    // At the maximum exponent, this seed still produces an index that fits in uint128.
    uint256 internal immutable MAX_INITIAL_INDEX = uint256(type(uint128).max).divWad(EXP_OVERFLOW.expWad().toUint256());

    /*//////////////////////////////////////////////////////////////////////////
                                     VARIABLES
    //////////////////////////////////////////////////////////////////////////*/

    address internal attacker = makeAddr("attacker");
    address internal signer;
    uint256 internal signerPk;

    /*//////////////////////////////////////////////////////////////////////////
                                    CONSTRUCTOR
    //////////////////////////////////////////////////////////////////////////*/

    constructor() {
        (signer, signerPk) = makeAddrAndKey("signer");
    }

    /*//////////////////////////////////////////////////////////////////////////
                                      HELPERS
    //////////////////////////////////////////////////////////////////////////*/

    /// @dev Signs the measurement and nonce for the verifier. This calls digest(), so call it before
    /// vm.expectRevert to keep verify() as the next external call.
    function signMeasurement(
        ECDSAVerifier verifier,
        uint256 pk,
        uint256[] memory measurement,
        uint256 nonce
    )
        internal
        view
        returns (bytes memory signature, bytes memory inputs)
    {
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(pk, verifier.digest(measurement, nonce));
        signature = abi.encodePacked(r, s, v);
        inputs = abi.encode(measurement, nonce);
    }

    function toArray(uint256 a) internal pure returns (uint256[] memory array) {
        array = new uint256[](1);
        array[0] = a;
    }

    function toArray(uint256 a, uint256 b) internal pure returns (uint256[] memory array) {
        array = new uint256[](2);
        (array[0], array[1]) = (a, b);
    }

    function toArray(uint256 a, uint256 b, uint256 c) internal pure returns (uint256[] memory array) {
        array = new uint256[](3);
        (array[0], array[1], array[2]) = (a, b, c);
    }
}
