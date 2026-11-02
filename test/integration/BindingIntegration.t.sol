// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { GroupManager } from "src/core/group/GroupManager.sol";
import { Dominance } from "src/core/group/groupfns/Dominance.sol";
import { GMNormalize } from "src/core/group/transforms/GMNormalize.sol";
import { IdentityBeacon } from "src/core/identity/IdentityBeacon.sol";
import { StandaloneBeacon } from "src/core/standalone/StandaloneBeacon.sol";
import { CGBM } from "src/core/standalone/basefns/CGBM.sol";
import { Identity } from "src/core/standalone/preprocessors/Identity.sol";
import { Bounded } from "src/core/standalone/transforms/Bounded.sol";
import { ICallerBound } from "src/interfaces/ICallerBound.sol";
import { IMemberBeacon } from "src/interfaces/IMemberBeacon.sol";
import { ECDSAVerifier } from "src/verifiers/ECDSA/ECDSAVerifier.sol";
import { BaseTest } from "../utils/BaseTest.sol";

contract BindingIntegrationTest is BaseTest {
    uint256 internal constant _WAD = 1e18;

    function test_identityBeacon_DeployerBindsVerifierAndRejectsDirectVerifierCalls() public {
        ECDSAVerifier verifier = new ECDSAVerifier(signer, address(this));
        IdentityBeacon beacon = new IdentityBeacon(verifier, 100);

        assertEq(verifier.authorizedCaller(), address(0));
        verifier.bind(address(beacon));
        assertEq(verifier.authorizedCaller(), address(beacon));

        (bytes memory proof, bytes memory inputs) = signMeasurement(verifier, signerPk, toArray(123), 1);

        vm.prank(attacker);
        vm.expectRevert(ICallerBound.UnauthorizedCaller.selector);
        verifier.verify(proof, inputs);

        beacon.update(proof, inputs);
        (uint256 index,) = beacon.index();
        assertEq(index, 123);
    }

    function test_standaloneBeacon_DeployerBindsMutableChildrenAndStillUpdates() public {
        ECDSAVerifier verifier = new ECDSAVerifier(signer, address(this));
        Identity preprocessor = new Identity(_WAD);
        CGBM baseFn = new CGBM(0.1e18, _WAD, _WAD, _WAD / 2, _WAD, 1e14, address(this));
        Bounded transform = new Bounded(100, 200, _WAD);
        StandaloneBeacon beacon = new StandaloneBeacon(verifier, preprocessor, baseFn, transform, 150);

        verifier.bind(address(beacon));
        baseFn.bind(address(beacon));
        assertEq(verifier.authorizedCaller(), address(beacon));
        assertEq(baseFn.authorizedCaller(), address(beacon));

        (bytes memory proof, bytes memory inputs) = signMeasurement(verifier, signerPk, toArray(_WAD), 1);

        vm.prank(attacker);
        vm.expectRevert(ICallerBound.UnauthorizedCaller.selector);
        verifier.verify(proof, inputs);

        vm.prank(attacker);
        vm.expectRevert(ICallerBound.UnauthorizedCaller.selector);
        baseFn.zDelta(_WAD);

        beacon.update(proof, inputs);
        (uint256 index,) = beacon.index();
        assertGt(index, 150);
    }

    function test_groupManager_DeployerBindsMutableChildrenAndStillUpdatesMembers() public {
        ECDSAVerifier verifier = new ECDSAVerifier(signer, address(this));
        Dominance groupFn = new Dominance(3, 0.1e18, _WAD / 2, toArray(_WAD, _WAD), address(this));
        GMNormalize groupTransform = new GMNormalize(_WAD);

        int256[] memory initialZs = new int256[](2);
        GroupManager groupManager = new GroupManager(toArray(_WAD, _WAD), verifier, groupFn, groupTransform);

        verifier.bind(address(groupManager));
        groupFn.bind(address(groupManager));
        assertEq(verifier.authorizedCaller(), address(groupManager));
        assertEq(groupFn.authorizedCaller(), address(groupManager));

        (bytes memory proof, bytes memory inputs) =
            signMeasurement(verifier, signerPk, toArray(0.2e18, 0.3e18, 0.5e18), 1);

        vm.prank(attacker);
        vm.expectRevert(ICallerBound.UnauthorizedCaller.selector);
        verifier.verify(proof, inputs);

        vm.prank(attacker);
        vm.expectRevert(ICallerBound.UnauthorizedCaller.selector);
        groupFn.zSpaceIndices(initialZs, toArray(0.2e18, 0.3e18, 0.5e18));

        IMemberBeacon[] memory members = groupManager.memberBeacons();
        (uint256 before0,) = members[0].index();
        (uint256 before1,) = members[1].index();

        groupManager.update(proof, inputs);

        (uint256 after0,) = members[0].index();
        (uint256 after1,) = members[1].index();
        assertTrue(after0 != before0 || after1 != before1);
    }
}
