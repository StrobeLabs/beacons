// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

// Script output is intentional.
// solhint-disable no-console

import { FixedPointMathLib } from "solady/src/utils/FixedPointMathLib.sol";

import { GroupManager } from "../src/core/group/GroupManager.sol";
import { RelativeDominance } from "../src/core/group/groupfns/RelativeDominance.sol";
import { GMNormalize } from "../src/core/group/transforms/GMNormalize.sol";
import { ICallerBound } from "../src/interfaces/ICallerBound.sol";
import { IGroupFn } from "../src/interfaces/IGroupFn.sol";
import { IGroupManager } from "../src/interfaces/IGroupManager.sol";
import { IGroupTransform } from "../src/interfaces/IGroupTransform.sol";
import { IMemberBeacon } from "../src/interfaces/IMemberBeacon.sol";
import { IVerifier } from "../src/interfaces/IVerifier.sol";
import { Q96, WAD } from "../src/libraries/Constants.sol";
import { ECDSAVerifier } from "../src/verifiers/ECDSA/ECDSAVerifier.sol";
import { Script } from "forge-std/Script.sol";
import { Test } from "forge-std/Test.sol";
import { console } from "forge-std/console.sol";

contract RelativeDominanceScript is Script, Test {
    using FixedPointMathLib for *;

    uint256 public constant NUM_CLASSES = 6; // 1 irrelevant + 5 relevant
    uint256 public constant NUM_BEACONS = NUM_CLASSES - 1; // relevant classes only
    uint256 public constant INDEX_SCALE = Q96;

    uint256 public constant ALPHA = 0.1e18;
    uint256 public constant DECAY_FAST = 0.9e18;
    uint256 public constant DECAY_SLOW = 0.99e18;

    uint256 public constant UPDATE_COUNT = 1000;

    address public signer;
    uint256 public signerPk;

    function run() public {
        (signer, signerPk) = makeAddrAndKey("signer");

        // Initial EMA values for each relevant class
        uint256[] memory initialMFast = new uint256[](NUM_BEACONS);
        uint256[] memory initialMSlow = new uint256[](NUM_BEACONS);
        for (uint256 i = 0; i < NUM_BEACONS; i++) {
            initialMFast[i] = 0;
            initialMSlow[i] = 0;
        }

        IVerifier verifier = new ECDSAVerifier(signer, address(this));
        IGroupFn groupFn = new RelativeDominance(
            NUM_CLASSES, ALPHA, DECAY_FAST, DECAY_SLOW, initialMFast, initialMSlow, address(this)
        );
        IGroupTransform groupTransform = new GMNormalize(INDEX_SCALE);

        // Initial indices for relevant classes only
        uint256[] memory initialIndices = new uint256[](NUM_BEACONS);
        for (uint256 i = 0; i < NUM_BEACONS; i++) {
            initialIndices[i] = INDEX_SCALE;
        }

        IGroupManager manager = new GroupManager(initialIndices, verifier, groupFn, groupTransform);
        // this script is the binder for the CallerBound components; bind them to the manager
        ICallerBound(address(verifier)).bind(address(manager));
        ICallerBound(address(groupFn)).bind(address(manager));
        IMemberBeacon[] memory beacons = manager.memberBeacons();

        for (uint256 i = 0; i < UPDATE_COUNT; i++) {
            // Generate random prediction that sums to WAD (includes irrelevant class)
            uint256[] memory prediction = _randomPrediction();

            bytes32 digest = ECDSAVerifier(address(verifier)).digest(prediction, i);
            (uint8 v, bytes32 r, bytes32 s) = vm.sign(signerPk, digest);
            bytes memory signature = abi.encodePacked(r, s, v);
            bytes memory encodedInputs = abi.encode(prediction, i);

            manager.update(signature, encodedInputs);

            // Print all indices
            console.log("Update %d:", i);
            for (uint256 j = 0; j < NUM_BEACONS; j++) {
                (uint256 index,) = beacons[j].index();
                console.log("index[%d]: %18e prediction: %18e", j, index.divWad(INDEX_SCALE), prediction[j + 1]);
            }
        }
    }

    function _randomPrediction() internal view returns (uint256[] memory prediction) {
        prediction = new uint256[](NUM_CLASSES);
        uint256 sum;

        // Generate independent random values
        for (uint256 i = 0; i < NUM_CLASSES; i++) {
            prediction[i] = vm.randomUint(1, WAD);
            sum += prediction[i];
        }

        // Normalize to sum to WAD
        uint256 normalizedSum;
        for (uint256 i = 0; i < NUM_CLASSES - 1; i++) {
            prediction[i] = prediction[i].mulDiv(WAD, sum);
            normalizedSum += prediction[i];
        }
        prediction[NUM_CLASSES - 1] = WAD - normalizedSum;
    }
}
