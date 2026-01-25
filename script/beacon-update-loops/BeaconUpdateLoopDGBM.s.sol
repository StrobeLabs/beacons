// SPDX-License-Identifier: MIT
pragma solidity 0.8.30;

import {TwAvgBeacon} from "../../src/beacons/TwAvgBeacon.sol";
import {DGBM} from "../../src/index-engines/DGBM.sol";
import {Q96, WAD} from "../../src/libraries/Constants.sol";
import {ECDSAVerifierAdapter} from "../../src/verifiers/ECDSA/ECDSAVerifierAdapter.sol";
import {Logger} from "./utils/Logger.sol";
import {FixedPointMathLib} from "@solady/src/utils/FixedPointMathLib.sol";
import {Script} from "forge-std/Script.sol";
import {StdCheats} from "forge-std/StdCheats.sol";
import {console2} from "forge-std/console2.sol";

contract BeaconUpdateLoopDGBM is Script, StdCheats {
    using FixedPointMathLib for uint256;

    uint256 public constant THRESHOLD = WAD / 2; // 0.5
    uint256 public constant SIGMA_BASE = WAD / 100; // 0.01
    uint256 public constant POSITIVE_RATE = WAD / 2; // 0.5
    uint256 public constant SCALING_FACTOR = WAD; // 1

    address public immutable OWNER = makeAddr("owner");
    uint256 public constant INITIAL_INDEX = 50 * Q96; // 50
    uint16 public constant CARDINALITY_CAP = 100;
    uint256 public constant ITERATIONS = 100;
    uint32 public constant TW_AVG_WINDOW = 1 hours;
    uint256 public constant MIN_SKIP_INTERVAL = 0;
    uint256 public constant MAX_SKIP_INTERVAL = 1 hours;

    Logger public logger;

    function run() public {
        (address signer, uint256 signerPk) = makeAddrAndKey("signer");
        ECDSAVerifierAdapter adapter = new ECDSAVerifierAdapter(signer);
        DGBM engine = new DGBM(THRESHOLD, SIGMA_BASE, POSITIVE_RATE, SCALING_FACTOR);
        TwAvgBeacon beacon = new TwAvgBeacon(OWNER, adapter, engine, INITIAL_INDEX);
        beacon.increaseCardinalityCap(CARDINALITY_CAP);

        uint256 wadScaledInitialIndex = INITIAL_INDEX.fullMulDiv(WAD, Q96);
        uint256 wadScaledInitialTwAvgIndex = beacon.twAvg(TW_AVG_WINDOW).fullMulDiv(WAD, Q96);
        vm.startBroadcast();
        logger = new Logger(block.timestamp, wadScaledInitialIndex, wadScaledInitialTwAvgIndex);

        for (uint256 i = 0; i < ITERATIONS; i++) {
            skip(vm.randomUint(MIN_SKIP_INTERVAL, MAX_SKIP_INTERVAL));
            
            uint256 measurement = vm.randomUint(0, WAD);
            bytes32 digest = adapter.digest(measurement, i);
            (uint8 v, bytes32 r, bytes32 s) = vm.sign(signerPk, digest);

            bytes memory signature = abi.encodePacked(r, s, v);
            bytes memory encodedInputs = abi.encode(measurement, i);
            beacon.updateIndex(signature, encodedInputs);

            uint256 wadScaledIndex = beacon.index().fullMulDiv(WAD, Q96);
            uint256 wadScaledTwAvgIndex = beacon.twAvg(TW_AVG_WINDOW).fullMulDiv(WAD, Q96);
            logger.logUpdate(Logger.Update(block.timestamp, measurement, wadScaledIndex, wadScaledTwAvgIndex));
        }
        vm.stopBroadcast();
    }
}
