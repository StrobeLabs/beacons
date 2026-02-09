// SPDX-License-Identifier: MIT
pragma solidity 0.8.30;

import {VerifiableBeacon} from "../../src/core/standalone/verifiable/VerifiableBeacon.sol";
import {CGBM} from "../../src/index-engines/CGBM/CGBM.sol";
import {DGBM} from "../../src/index-engines/DGBM/DGBM.sol";
import {LBCGBM} from "../../src/index-engines/LBCGBM/LBCGBM.sol";
import {LBDGBM} from "../../src/index-engines/LBDGBM/LBDGBM.sol";
import {Q96, WAD} from "../../src/libraries/Constants.sol";
import {ECDSAVerifierAdapter} from "../../src/verifiers/ECDSA/ECDSAVerifierAdapter.sol";
import {Logger} from "./Logger.sol";
import {FixedPointMathLib} from "@solady/src/utils/FixedPointMathLib.sol";
import {LibCall} from "@solady/src/utils/LibCall.sol";
import {Script} from "forge-std/Script.sol";
import {StdCheats} from "forge-std/StdCheats.sol";

contract BeaconUpdateLoop is Script, StdCheats {
    using FixedPointMathLib for uint256;
    using LibCall for address;

    uint256 public constant THRESHOLD = WAD / 2; // 0.5
    uint256 public constant SIGMA_BASE = WAD / 100; // 0.01
    uint256 public constant POSITIVE_RATE = WAD / 2; // 0.5
    uint256 public constant SCALING_FACTOR = WAD; // 1

    bool public constant QUADRATIC_POWER_LAW = false;
    uint256 public constant ALPHA = 2 * WAD; // 2
    uint256 public constant FLOOR = 0;
    uint256 public constant INITIAL_SIGMA_RATIO = WAD; // 1
    bool public constant VARIANCE_SCALING = false;
    uint256 public constant DECAY = WAD; // 1

    uint256 public constant STEEPNESS = WAD / 2; // 0.5
    uint256 public constant LOWER = 0;
    uint256 public constant UPPER = 100 * Q96; // 100

    address public immutable OWNER = makeAddr("owner");
    uint256 public constant INITIAL_INDEX = 50 * Q96; // 50
    uint16 public constant CARDINALITY_CAP = 100;
    uint256 public constant ITERATIONS = 100;
    uint32 public constant TW_AVG_WINDOW = 1 hours;
    uint256 public constant MIN_SKIP_INTERVAL = 0;
    uint256 public constant MAX_SKIP_INTERVAL = 1 hours;

    function run() public {
        (address signer, uint256 signerPk) = makeAddrAndKey("signer");

        ECDSAVerifierAdapter dgbmAdapter = new ECDSAVerifierAdapter(signer);
        ECDSAVerifierAdapter cgbmAdapter = new ECDSAVerifierAdapter(signer);
        ECDSAVerifierAdapter lbcgbmAdapter = new ECDSAVerifierAdapter(signer);
        ECDSAVerifierAdapter lbdgbmAdapter = new ECDSAVerifierAdapter(signer);

        DGBM dgbmEngine = new DGBM(THRESHOLD, SIGMA_BASE, POSITIVE_RATE, DECAY, SCALING_FACTOR);
        CGBM cgbmEngine = new CGBM(SIGMA_BASE, ALPHA, INITIAL_SIGMA_RATIO, VARIANCE_SCALING, DECAY, SCALING_FACTOR);
        LBCGBM lbcgbmEngine = new LBCGBM(
            SIGMA_BASE,
            ALPHA,
            INITIAL_SIGMA_RATIO,
            VARIANCE_SCALING,
            DECAY,
            SCALING_FACTOR,
            STEEPNESS,
            LOWER,
            UPPER,
            INITIAL_INDEX
        );
        LBDGBM lbdgbmEngine = new LBDGBM(
            THRESHOLD, SIGMA_BASE, POSITIVE_RATE, DECAY, SCALING_FACTOR, STEEPNESS, LOWER, UPPER, INITIAL_INDEX
        );

        VerifiableBeacon dgbmBeacon = new VerifiableBeacon(OWNER, dgbmAdapter, dgbmEngine, INITIAL_INDEX);
        VerifiableBeacon cgbmBeacon = new VerifiableBeacon(OWNER, cgbmAdapter, cgbmEngine, INITIAL_INDEX);
        VerifiableBeacon lbcgbmBeacon = new VerifiableBeacon(OWNER, lbcgbmAdapter, lbcgbmEngine, INITIAL_INDEX);
        VerifiableBeacon lbdgbmBeacon = new VerifiableBeacon(OWNER, lbdgbmAdapter, lbdgbmEngine, INITIAL_INDEX);

        dgbmBeacon.increaseCardinalityCap(CARDINALITY_CAP);
        cgbmBeacon.increaseCardinalityCap(CARDINALITY_CAP);
        lbcgbmBeacon.increaseCardinalityCap(CARDINALITY_CAP);
        lbdgbmBeacon.increaseCardinalityCap(CARDINALITY_CAP);

        uint256 wadScaledDgbmInitialIndex = dgbmBeacon.index().fullMulDiv(WAD, Q96);
        uint256 wadScaledCgbmInitialIndex = cgbmBeacon.index().fullMulDiv(WAD, Q96);
        uint256 wadScaledLbcgbmInitialIndex = lbcgbmBeacon.index().fullMulDiv(WAD, Q96);
        uint256 wadScaledLbdgbmInitialIndex = lbdgbmBeacon.index().fullMulDiv(WAD, Q96);

        uint256 wadScaledDgbmInitialTwAvgIndex = dgbmBeacon.twAvg(TW_AVG_WINDOW).fullMulDiv(WAD, Q96);
        uint256 wadScaledCgbmInitialTwAvgIndex = cgbmBeacon.twAvg(TW_AVG_WINDOW).fullMulDiv(WAD, Q96);
        uint256 wadScaledLbcgbmInitialTwAvgIndex = lbcgbmBeacon.twAvg(TW_AVG_WINDOW).fullMulDiv(WAD, Q96);
        uint256 wadScaledLbdgbmInitialTwAvgIndex = lbdgbmBeacon.twAvg(TW_AVG_WINDOW).fullMulDiv(WAD, Q96);

        vm.startBroadcast();
        address logger = address(new Logger());

        logger.callContract(
            abi.encodeWithSelector(
                Logger.initializeBeacon.selector,
                "DGBM",
                block.timestamp,
                wadScaledDgbmInitialIndex,
                wadScaledDgbmInitialTwAvgIndex
            )
        );
        logger.callContract(
            abi.encodeWithSelector(
                Logger.initializeBeacon.selector,
                "CGBM",
                block.timestamp,
                wadScaledCgbmInitialIndex,
                wadScaledCgbmInitialTwAvgIndex
            )
        );
        logger.callContract(
            abi.encodeWithSelector(
                Logger.initializeBeacon.selector,
                "LBCGBM",
                block.timestamp,
                wadScaledLbcgbmInitialIndex,
                wadScaledLbcgbmInitialTwAvgIndex
            )
        );
        logger.callContract(
            abi.encodeWithSelector(
                Logger.initializeBeacon.selector,
                "LBDGBM",
                block.timestamp,
                wadScaledLbdgbmInitialIndex,
                wadScaledLbdgbmInitialTwAvgIndex
            )
        );
        vm.stopBroadcast();

        for (uint256 i = 0; i < ITERATIONS; i++) {
            skip(vm.randomUint(MIN_SKIP_INTERVAL, MAX_SKIP_INTERVAL));
            uint256 measurement = vm.randomUint(0, WAD);

            // DGBM
            bytes32 dgbmDigest = dgbmAdapter.digest(measurement, i);
            (uint8 v1, bytes32 r1, bytes32 s1) = vm.sign(signerPk, dgbmDigest);
            bytes memory dgbmSignature = abi.encodePacked(r1, s1, v1);
            bytes memory dgbmEncodedInputs = abi.encode(measurement, i);
            dgbmBeacon.updateIndex(dgbmSignature, dgbmEncodedInputs);

            // CGBM
            bytes32 cgbmDigest = cgbmAdapter.digest(measurement, i);
            (uint8 v2, bytes32 r2, bytes32 s2) = vm.sign(signerPk, cgbmDigest);
            bytes memory cgbmSignature = abi.encodePacked(r2, s2, v2);
            bytes memory cgbmEncodedInputs = abi.encode(measurement, i);
            cgbmBeacon.updateIndex(cgbmSignature, cgbmEncodedInputs);

            // LBCGBM
            bytes32 lbcgbmDigest = lbcgbmAdapter.digest(measurement, i);
            (uint8 v3, bytes32 r3, bytes32 s3) = vm.sign(signerPk, lbcgbmDigest);
            bytes memory lbcgbmSignature = abi.encodePacked(r3, s3, v3);
            bytes memory lbcgbmEncodedInputs = abi.encode(measurement, i);
            lbcgbmBeacon.updateIndex(lbcgbmSignature, lbcgbmEncodedInputs);

            // LBDGBM
            bytes32 lbdgbmDigest = lbdgbmAdapter.digest(measurement, i);
            (uint8 v4, bytes32 r4, bytes32 s4) = vm.sign(signerPk, lbdgbmDigest);
            bytes memory lbdgbmSignature = abi.encodePacked(r4, s4, v4);
            bytes memory lbdgbmEncodedInputs = abi.encode(measurement, i);
            lbdgbmBeacon.updateIndex(lbdgbmSignature, lbdgbmEncodedInputs);

            uint256 wadScaledDgbmIndex = dgbmBeacon.index().fullMulDiv(WAD, Q96);
            uint256 wadScaledCgbmIndex = cgbmBeacon.index().fullMulDiv(WAD, Q96);
            uint256 wadScaledLbcgbmIndex = lbcgbmBeacon.index().fullMulDiv(WAD, Q96);
            uint256 wadScaledLbdgbmIndex = lbdgbmBeacon.index().fullMulDiv(WAD, Q96);

            uint256 wadScaledDgbmTwAvgIndex = dgbmBeacon.twAvg(TW_AVG_WINDOW).fullMulDiv(WAD, Q96);
            uint256 wadScaledCgbmTwAvgIndex = cgbmBeacon.twAvg(TW_AVG_WINDOW).fullMulDiv(WAD, Q96);
            uint256 wadScaledLbcgbmTwAvgIndex = lbcgbmBeacon.twAvg(TW_AVG_WINDOW).fullMulDiv(WAD, Q96);
            uint256 wadScaledLbdgbmTwAvgIndex = lbdgbmBeacon.twAvg(TW_AVG_WINDOW).fullMulDiv(WAD, Q96);

            vm.startBroadcast();
            logger.callContract(
                abi.encodeWithSelector(
                    Logger.logUpdate.selector,
                    "DGBM",
                    block.timestamp,
                    measurement,
                    wadScaledDgbmIndex,
                    wadScaledDgbmTwAvgIndex
                )
            );
            logger.callContract(
                abi.encodeWithSelector(
                    Logger.logUpdate.selector,
                    "CGBM",
                    block.timestamp,
                    measurement,
                    wadScaledCgbmIndex,
                    wadScaledCgbmTwAvgIndex
                )
            );
            logger.callContract(
                abi.encodeWithSelector(
                    Logger.logUpdate.selector,
                    "LBCGBM",
                    block.timestamp,
                    measurement,
                    wadScaledLbcgbmIndex,
                    wadScaledLbcgbmTwAvgIndex
                )
            );
            logger.callContract(
                abi.encodeWithSelector(
                    Logger.logUpdate.selector,
                    "LBDGBM",
                    block.timestamp,
                    measurement,
                    wadScaledLbdgbmIndex,
                    wadScaledLbdgbmTwAvgIndex
                )
            );
            vm.stopBroadcast();
        }
    }
}
