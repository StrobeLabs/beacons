// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

// solhint-disable no-console

import { FixedPointMathLib } from "solady/src/utils/FixedPointMathLib.sol";

import { StandaloneBeacon } from "../src/core/standalone/StandaloneBeacon.sol";
import { DGBM } from "../src/core/standalone/basefns/DGBM.sol";
import { Threshold } from "../src/core/standalone/preprocessors/Threshold.sol";
import { Unbounded } from "../src/core/standalone/transforms/Unbounded.sol";
import { IBaseFn } from "../src/interfaces/IBaseFn.sol";
import { ICallerBound } from "../src/interfaces/ICallerBound.sol";
import { IPreprocessor } from "../src/interfaces/IPreprocessor.sol";
import { IStandaloneBeacon } from "../src/interfaces/IStandaloneBeacon.sol";
import { ITransform } from "../src/interfaces/ITransform.sol";
import { IVerifier } from "../src/interfaces/IVerifier.sol";
import { Q96, WAD } from "../src/libraries/Constants.sol";
import { ECDSAVerifier } from "../src/verifiers/ECDSA/ECDSAVerifier.sol";
import { Script } from "forge-std/Script.sol";
import { Test } from "forge-std/Test.sol";
import { console } from "forge-std/console.sol";

contract BinaryDGBMUnbounded is Script, Test {
    using FixedPointMathLib for *;

    uint256 public immutable MEASUREMENT_SCALE = WAD;
    uint256 public immutable THRESHOLD = 0.5e18;

    uint256 public immutable SIGMA_BASE = 0.01e18;
    uint256 public immutable DECAY = 0.99e18;
    uint256 public immutable SCALING_FACTOR = 1e18;
    uint256 public immutable INITIAL_POSITIVE_RATE = 0.5e18;

    // The maximum exponent puts the upper limit for a uint128-safe initial index at about 8.8 * Q96.
    uint256 public immutable INITIAL_INDEX = 5 * Q96;

    uint256 public immutable UPDATE_COUNT = 1000;

    address public signer;
    uint256 public signerPk;

    function run() public {
        (signer, signerPk) = makeAddrAndKey("signer");

        IVerifier verifier = new ECDSAVerifier(signer, address(this));
        IPreprocessor preprocessor = new Threshold(MEASUREMENT_SCALE, THRESHOLD);
        IBaseFn baseFn = new DGBM(SIGMA_BASE, DECAY, SCALING_FACTOR, INITIAL_POSITIVE_RATE, address(this));
        ITransform transform = new Unbounded(INITIAL_INDEX);
        IStandaloneBeacon beacon = new StandaloneBeacon(verifier, preprocessor, baseFn, transform, INITIAL_INDEX);
        ICallerBound(address(verifier)).bind(address(beacon));
        ICallerBound(address(baseFn)).bind(address(beacon));

        for (uint256 i = 0; i < UPDATE_COUNT; i++) {
            uint256[] memory measurement = new uint256[](1);
            measurement[0] = vm.randomUint(0, MEASUREMENT_SCALE);

            bytes32 digest1 = ECDSAVerifier(address(verifier)).digest(measurement, i);
            (uint8 v, bytes32 r, bytes32 s) = vm.sign(signerPk, digest1);
            bytes memory signature = abi.encodePacked(r, s, v);
            bytes memory encodedInputs = abi.encode(measurement, i);

            beacon.update(signature, encodedInputs);
            (uint256 index,) = beacon.index();
            console.log("index: %18e", index.divWad(Q96));
        }
    }
}
