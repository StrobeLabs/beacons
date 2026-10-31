// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

// Script output is intentional.
// solhint-disable no-console

import { FixedPointMathLib } from "solady/src/utils/FixedPointMathLib.sol";

import { GroupManager } from "../src/core/group/GroupManager.sol";
import { DiscreteAllocation } from "../src/core/group/groupfns/DiscreteAllocation.sol";
import { Softmax } from "../src/core/group/transforms/Softmax.sol";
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

contract DiscreteAllocationScript is Script, Test {
    using FixedPointMathLib for *;

    uint256 public constant NUM_CLASSES = 6; // 1 irrelevant + 5 relevant
    uint256 public constant NUM_BEACONS = NUM_CLASSES - 1; // relevant classes only
    uint256 public constant INDEX_SCALE = Q96;

    uint256 public constant SIGMA_BASE = 0.01e18;
    uint256 public constant SCALE_FACTOR = 1e18;
    uint256 public constant STEEPNESS = 1e18;

    uint256 public constant DECAY = 1e18;

    uint256 public constant UPDATE_COUNT = 100;

    address public signer;
    uint256 public signerPk;

    function run() public {
        (signer, signerPk) = makeAddrAndKey("signer");

        // Class probabilities including irrelevant class at index 0
        uint256[] memory classProbs = new uint256[](NUM_CLASSES);
        for (uint256 i = 0; i < NUM_CLASSES; i++) {
            classProbs[i] = WAD / NUM_CLASSES;
        }
        // Adjust last to ensure sum == WAD
        classProbs[NUM_CLASSES - 1] = WAD - (WAD / NUM_CLASSES) * (NUM_CLASSES - 1);

        IVerifier verifier = new ECDSAVerifier(signer, address(this));
        IGroupFn groupFn = new DiscreteAllocation(classProbs, SIGMA_BASE, SCALE_FACTOR, DECAY);
        IGroupTransform groupTransform = new Softmax(STEEPNESS, INDEX_SCALE);

        // Initial indices for relevant classes only
        uint256[] memory initialIndices = new uint256[](NUM_BEACONS);
        for (uint256 i = 0; i < NUM_BEACONS; i++) {
            initialIndices[i] = INDEX_SCALE / NUM_BEACONS;
        }

        IGroupManager manager = new GroupManager(initialIndices, verifier, groupFn, groupTransform);
        // only the verifier is CallerBound here; bind it to the manager (this script is its binder)
        ICallerBound(address(verifier)).bind(address(manager));
        IMemberBeacon[] memory beacons = manager.memberBeacons();

        for (uint256 i = 0; i < UPDATE_COUNT; i++) {
            // Generate random prediction that sums to WAD (includes irrelevant class)
            uint256[] memory prediction = _randomPrediction();

            bytes32 digest = ECDSAVerifier(address(verifier)).digest(prediction, i);
            (uint8 v, bytes32 r, bytes32 s) = vm.sign(signerPk, digest);
            bytes memory signature = abi.encodePacked(r, s, v);
            bytes memory encodedInputs = abi.encode(prediction, i);

            // Skip update if irrelevant class has highest prediction (causes revert)
            try manager.update(signature, encodedInputs) {
                // Print all indices
                console.log("Update %d:", i);
                for (uint256 j = 0; j < NUM_BEACONS; j++) {
                    (uint256 index,) = beacons[j].index();
                    console.log("index[%d]: %18e prediction: %18e", j, index.divWad(INDEX_SCALE), prediction[j + 1]);
                }
            } catch {
                console.log("Update %d: skipped (irrelevant class highest)", i);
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
