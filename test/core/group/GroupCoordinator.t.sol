// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import {GroupCoordinator} from "../../../src/core/group/verifiable/GroupCoordinator.sol";
import {GroupCoordinatorFactory} from "../../../src/core/group/verifiable/GroupCoordinatorFactory.sol";
import {GroupMemberAdapter} from "../../../src/core/group/verifiable/GroupMemberAdapter.sol";
import {SimplexDGBM} from "../../../src/group-index-engines/SimplexDGBM/SimplexDGBM.sol";
import {SimplexDGBMFactory} from "../../../src/group-index-engines/SimplexDGBM/SimplexDGBMFactory.sol";
import {IBeacon} from "../../../src/interfaces/IBeacon.sol";
import {IGroupCoordinator} from "../../../src/interfaces/IGroupCoordinator.sol";
import {IVerifiableBeacon} from "../../../src/interfaces/IVerifiableBeacon.sol";
import {ECDSAGroupVerifierAdapter} from "../../../src/verifiers/ECDSA/ECDSAGroupVerifierAdapter.sol";
import {Test} from "forge-std/Test.sol";

contract GroupCoordinatorTest is Test {
    uint256 constant WAD = 1e18;

    address public owner;
    address public signer;
    uint256 public signerPk;

    GroupCoordinatorFactory public coordinatorFactory;
    SimplexDGBMFactory public engineFactory;
    ECDSAGroupVerifierAdapter public groupAdapter;
    SimplexDGBM public groupEngine;

    IGroupCoordinator public coordinator;
    IVerifiableBeacon[] public members;

    function setUp() public {
        owner = makeAddr("owner");
        (signer, signerPk) = makeAddrAndKey("signer");

        // Create factories
        coordinatorFactory = new GroupCoordinatorFactory();
        engineFactory = new SimplexDGBMFactory();

        // Create group verifier adapter
        groupAdapter = new ECDSAGroupVerifierAdapter(signer);

        // Create group index engine with 3 classes
        uint256[] memory classProbs = new uint256[](3);
        classProbs[0] = WAD / 3;
        classProbs[1] = WAD / 3;
        classProbs[2] = WAD - (WAD / 3) - (WAD / 3);

        groupEngine = engineFactory.createIndexEngine(3, 0.1e18, 1e18, 1e18, classProbs, type(uint256).max);

        // Create group coordinator with members
        (coordinator, members) = coordinatorFactory.createGroup(owner, groupAdapter, groupEngine);
    }

    function test_factoryCreatesCorrectStructure() public {
        // Verify coordinator is created
        assertEq(coordinator.classCount(), 3);

        // Verify members array
        assertEq(members.length, 3);

        // Verify each member is owned by coordinator
        for (uint256 i = 0; i < 3; i++) {
            // Members should have initial indices from engine
            uint256 memberIndex = members[i].index();
            assertGt(memberIndex, 0);
        }
    }

    function test_membersAreRealVerifiableBeacons() public {
        // Each member should implement IBeacon interface
        for (uint256 i = 0; i < 3; i++) {
            IBeacon beacon = IBeacon(address(members[i]));

            // Should have a valid index
            uint256 index = beacon.index();
            assertGt(index, 0);
        }
    }

    function test_updateGroup_updatesAllMembers() public {
        // Capture initial indices
        uint256[] memory initialIndices = new uint256[](3);
        for (uint256 i = 0; i < 3; i++) {
            initialIndices[i] = members[i].index();
        }

        // Create measurements where class 0 wins
        uint256[] memory measurements = new uint256[](3);
        measurements[0] = 0.7e18;
        measurements[1] = 0.15e18;
        measurements[2] = 0.15e18;

        // Sign and submit
        bytes memory signature = _signMeasurements(measurements, 1);
        bytes memory inputs = abi.encode(measurements, uint256(1));

        coordinator.updateGroup(signature, inputs);

        // Verify all members updated
        uint256 sum = 0;
        for (uint256 i = 0; i < 3; i++) {
            uint256 newIndex = members[i].index();
            sum += newIndex;

            // Class 0 should increase
            if (i == 0) assertGt(newIndex, initialIndices[i]);
        }

        // Simplex invariant: sum should equal WAD
        assertEq(sum, WAD);
    }

    function test_latestIndex_returnsCorrectValue() public {
        uint256[] memory measurements = new uint256[](3);
        measurements[0] = 0.5e18;
        measurements[1] = 0.3e18;
        measurements[2] = 0.2e18;

        bytes memory signature = _signMeasurements(measurements, 1);
        bytes memory inputs = abi.encode(measurements, uint256(1));

        coordinator.updateGroup(signature, inputs);

        // latestIndex should match member index
        for (uint256 i = 0; i < 3; i++) {
            assertEq(coordinator.latestIndex(i), members[i].index());
        }
    }

    function test_membersTwAvg() public {
        // First update
        uint256[] memory measurements1 = new uint256[](3);
        measurements1[0] = 0.6e18;
        measurements1[1] = 0.2e18;
        measurements1[2] = 0.2e18;

        bytes memory signature1 = _signMeasurements(measurements1, 1);
        bytes memory inputs1 = abi.encode(measurements1, uint256(1));
        coordinator.updateGroup(signature1, inputs1);

        // Advance time
        vm.warp(block.timestamp + 60);

        // Second update
        uint256[] memory measurements2 = new uint256[](3);
        measurements2[0] = 0.4e18;
        measurements2[1] = 0.3e18;
        measurements2[2] = 0.3e18;

        bytes memory signature2 = _signMeasurements(measurements2, 2);
        bytes memory inputs2 = abi.encode(measurements2, uint256(2));
        coordinator.updateGroup(signature2, inputs2);

        // Each member should have TWA functionality
        for (uint256 i = 0; i < 3; i++) {
            uint256 twAvg = members[i].twAvg(30); // 30 second lookback
            assertGt(twAvg, 0);
        }
    }

    function test_groupUpdated_emitsEvent() public {
        uint256[] memory measurements = new uint256[](3);
        measurements[0] = 0.5e18;
        measurements[1] = 0.25e18;
        measurements[2] = 0.25e18;

        bytes memory signature = _signMeasurements(measurements, 1);
        bytes memory inputs = abi.encode(measurements, uint256(1));

        vm.expectEmit(false, false, false, false);
        emit IGroupCoordinator.GroupUpdated(new uint256[](3));

        coordinator.updateGroup(signature, inputs);
    }

    function test_setGroupVerifierAdapter_onlyOwner() public {
        ECDSAGroupVerifierAdapter newAdapter = new ECDSAGroupVerifierAdapter(signer);

        vm.prank(makeAddr("notOwner"));
        vm.expectRevert();
        GroupCoordinator(address(coordinator)).setGroupVerifierAdapter(newAdapter);

        vm.prank(owner);
        GroupCoordinator(address(coordinator)).setGroupVerifierAdapter(newAdapter);

        assertEq(address(coordinator.groupVerifierAdapter()), address(newAdapter));
    }

    function test_setGroupIndexEngine_onlyOwner() public {
        uint256[] memory classProbs = new uint256[](3);
        classProbs[0] = WAD / 3;
        classProbs[1] = WAD / 3;
        classProbs[2] = WAD - (WAD / 3) - (WAD / 3);

        SimplexDGBM newEngine = engineFactory.createIndexEngine(3, 0.2e18, 1e18, 1e18, classProbs, type(uint256).max);

        vm.prank(makeAddr("notOwner"));
        vm.expectRevert();
        GroupCoordinator(address(coordinator)).setGroupIndexEngine(newEngine);

        vm.prank(owner);
        GroupCoordinator(address(coordinator)).setGroupIndexEngine(newEngine);

        assertEq(address(coordinator.groupIndexEngine()), address(newEngine));
    }

    function test_setGroupIndexEngine_revert_classCountMismatch() public {
        // Create engine with wrong class count
        uint256[] memory classProbs = new uint256[](4);
        classProbs[0] = 0.25e18;
        classProbs[1] = 0.25e18;
        classProbs[2] = 0.25e18;
        classProbs[3] = 0.25e18;

        SimplexDGBM wrongEngine = engineFactory.createIndexEngine(4, 0.2e18, 1e18, 1e18, classProbs, type(uint256).max);

        vm.prank(owner);
        vm.expectRevert(IGroupCoordinator.LengthMismatch.selector);
        GroupCoordinator(address(coordinator)).setGroupIndexEngine(wrongEngine);
    }

    function testFuzz_multipleUpdates_maintainInvariant(uint256 seed) public {
        uint256 numUpdates = bound(seed, 1, 20);

        for (uint256 update = 0; update < numUpdates; update++) {
            // Generate random measurements that are guaranteed to sum to WAD
            uint256[] memory measurements = new uint256[](3);
            uint256 hash0 = uint256(keccak256(abi.encode(seed, update, uint256(0))));
            uint256 hash1 = uint256(keccak256(abi.encode(seed, update, uint256(1))));

            // Ensure measurements are reasonable (between 10% and 60% each)
            measurements[0] = (hash0 % (WAD / 2)) + (WAD / 10);
            measurements[1] = (hash1 % (WAD / 4)) + (WAD / 10);

            // Ensure measurements[2] is positive
            uint256 used = measurements[0] + measurements[1];
            if (used >= WAD) {
                // Scale down if needed
                measurements[0] = measurements[0] / 2;
                measurements[1] = measurements[1] / 2;
                used = measurements[0] + measurements[1];
            }
            measurements[2] = WAD - used;

            bytes memory signature = _signMeasurements(measurements, update + 1);
            bytes memory inputs = abi.encode(measurements, update + 1);

            coordinator.updateGroup(signature, inputs);

            // Verify simplex invariant after each update
            uint256 sum = 0;
            for (uint256 i = 0; i < 3; i++) {
                sum += members[i].index();
            }
            assertEq(sum, WAD);
        }
    }

    function _signMeasurements(uint256[] memory measurements, uint256 nonce) internal view returns (bytes memory) {
        bytes32 digest = groupAdapter.digest(measurements, nonce);
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(signerPk, digest);
        return abi.encodePacked(r, s, v);
    }
}
