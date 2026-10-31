// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { GroupManager } from "../../src/core/group/GroupManager.sol";
import { GMNormalize } from "../../src/core/group/transforms/GMNormalize.sol";
import { Softmax } from "../../src/core/group/transforms/Softmax.sol";
import { IGroupFn } from "../../src/interfaces/IGroupFn.sol";
import { IMemberBeacon } from "../../src/interfaces/IMemberBeacon.sol";
import { IVerifier } from "../../src/interfaces/IVerifier.sol";
import { Q96, WAD } from "../../src/libraries/Constants.sol";
import { Test } from "forge-std/Test.sol";

contract GroupManagerTest is Test {
    function test_MemberBeacon_Index_TracksLastAcceptedUpdate() public {
        uint256 t0 = 1_000_000;
        vm.warp(t0);

        Softmax transform = new Softmax(WAD, Q96);
        int256[] memory initialZSpaceIndices = new int256[](3);
        initialZSpaceIndices[0] = -1e18;
        initialZSpaceIndices[1] = 0;
        initialZSpaceIndices[2] = 1e18;
        uint256[] memory initialIndices = transform.toIndices(initialZSpaceIndices);

        GroupManager manager =
            new GroupManager(initialIndices, new MockGroupVerifier(), new ConstantGroupFn(), transform);
        IMemberBeacon[] memory beacons = manager.memberBeacons();

        for (uint256 i = 0; i < beacons.length; i++) {
            (uint256 index, uint256 updatedAt) = beacons[i].index();
            assertEq(index, initialIndices[i]);
            assertEq(updatedAt, t0);
        }

        vm.warp(t0 + 1 days);
        manager.update("", abi.encode(_predictionArray(3)));

        for (uint256 i = 0; i < beacons.length; i++) {
            (, uint256 updatedAt) = beacons[i].index();
            assertEq(updatedAt, t0 + 1 days);
        }
    }

    function test_SoftmaxInitialization_DoesNotResetIndicesOnFirstUpdate() public {
        Softmax transform = new Softmax(WAD, Q96);
        int256[] memory initialZSpaceIndices = new int256[](3);
        initialZSpaceIndices[0] = -1e18;
        initialZSpaceIndices[1] = 0;
        initialZSpaceIndices[2] = 1e18;

        uint256[] memory initialIndices = transform.toIndices(initialZSpaceIndices);
        GroupManager manager =
            new GroupManager(initialIndices, new MockGroupVerifier(), new ConstantGroupFn(), transform);

        IMemberBeacon[] memory beacons = manager.memberBeacons();
        manager.update("", abi.encode(_predictionArray(3)));

        for (uint256 i = 0; i < beacons.length; i++) {
            (uint256 index,) = beacons[i].index();
            assertApproxEqAbs(index, initialIndices[i], initialIndices[i] / 1e9 + 1);
        }
    }

    function test_GMNormalizeInitialization_DoesNotResetIndicesOnFirstUpdate() public {
        GMNormalize transform = new GMNormalize(Q96);
        int256[] memory initialZSpaceIndices = new int256[](3);
        initialZSpaceIndices[0] = -1e18;
        initialZSpaceIndices[1] = 0;
        initialZSpaceIndices[2] = 1e18;

        uint256[] memory initialIndices = transform.toIndices(initialZSpaceIndices);
        GroupManager manager =
            new GroupManager(initialIndices, new MockGroupVerifier(), new ConstantGroupFn(), transform);

        IMemberBeacon[] memory beacons = manager.memberBeacons();
        manager.update("", abi.encode(_predictionArray(3)));

        for (uint256 i = 0; i < beacons.length; i++) {
            (uint256 index,) = beacons[i].index();
            assertApproxEqAbs(index, initialIndices[i], initialIndices[i] / 1e9 + 1);
        }
    }
}

contract MockGroupVerifier is IVerifier {
    function verify(bytes calldata, bytes calldata inputs) external pure returns (uint256[] memory measurement) {
        measurement = abi.decode(inputs, (uint256[]));
    }
}

contract ConstantGroupFn is IGroupFn {
    function zSpaceIndices(int256[] memory oldZSpaceIndices, uint256[] memory) external pure returns (int256[] memory) {
        return oldZSpaceIndices;
    }
}

function _predictionArray(uint256 length) pure returns (uint256[] memory values) {
    values = new uint256[](length);
}
