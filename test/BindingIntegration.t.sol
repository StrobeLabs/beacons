// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import {GroupManager} from "../src/core/group/GroupManager.sol";
import {Dominance} from "../src/core/group/groupfns/Dominance.sol";
import {GMNormalize} from "../src/core/group/transforms/GMNormalize.sol";
import {IdentityBeacon} from "../src/core/identity/IdentityBeacon.sol";
import {StandaloneBeacon} from "../src/core/standalone/StandaloneBeacon.sol";
import {CGBM} from "../src/core/standalone/basefns/CGBM.sol";
import {Identity} from "../src/core/standalone/preprocessors/Identity.sol";
import {Bounded} from "../src/core/standalone/transforms/Bounded.sol";
import {IBaseFn} from "../src/interfaces/IBaseFn.sol";
import {ICallerBound} from "../src/interfaces/ICallerBound.sol";
import {IGroupFn} from "../src/interfaces/IGroupFn.sol";
import {IMemberBeacon} from "../src/interfaces/IMemberBeacon.sol";
import {IVerifier} from "../src/interfaces/IVerifier.sol";
import {ECDSAVerifier} from "../src/verifiers/ECDSA/ECDSAVerifier.sol";
import {Test} from "forge-std/Test.sol";

contract BindingIntegrationTest is Test {
    uint256 internal constant WAD = 1e18;

    address internal signer;
    uint256 internal signerPk;
    address internal attacker;

    function setUp() public {
        (signer, signerPk) = makeAddrAndKey("signer");
        attacker = makeAddr("attacker");
    }

    function test_identityBeacon_DeployerBindsVerifierAndRejectsDirectVerifierCalls() public {
        ECDSAVerifier verifier = new ECDSAVerifier(signer, address(this));
        IdentityBeacon beacon = new IdentityBeacon(verifier, 100);

        // the parent no longer auto-binds; the deployer (this test, the binder) binds explicitly
        assertEq(verifier.authorizedCaller(), address(0));
        verifier.bind(address(beacon));
        assertEq(verifier.authorizedCaller(), address(beacon));

        bytes memory proof;
        bytes memory inputs;
        (proof, inputs) = _signedMeasurement(verifier, _singleMeasurement(123), 1);

        vm.prank(attacker);
        vm.expectRevert(ICallerBound.UnauthorizedCaller.selector);
        verifier.verify(proof, inputs);

        beacon.update(proof, inputs);
        (uint256 index,) = beacon.index();
        assertEq(index, 123);
    }

    function test_standaloneBeacon_DeployerBindsMutableChildrenAndStillUpdates() public {
        ECDSAVerifier verifier = new ECDSAVerifier(signer, address(this));
        Identity preprocessor = new Identity(WAD);
        CGBM baseFn = new CGBM(0.1e18, WAD, WAD, WAD / 2, WAD, 1e14, address(this));
        Bounded transform = new Bounded(100, 200, WAD);
        StandaloneBeacon beacon = new StandaloneBeacon(verifier, preprocessor, baseFn, transform, 150);

        // the deployer (this test, the binder of both CallerBound children) binds them to the beacon
        verifier.bind(address(beacon));
        baseFn.bind(address(beacon));
        assertEq(verifier.authorizedCaller(), address(beacon));
        assertEq(baseFn.authorizedCaller(), address(beacon));

        bytes memory proof;
        bytes memory inputs;
        (proof, inputs) = _signedMeasurement(verifier, _singleMeasurement(WAD), 1);

        vm.prank(attacker);
        vm.expectRevert(ICallerBound.UnauthorizedCaller.selector);
        verifier.verify(proof, inputs);

        vm.prank(attacker);
        vm.expectRevert(ICallerBound.UnauthorizedCaller.selector);
        baseFn.zDelta(WAD);

        beacon.update(proof, inputs);
        (uint256 index,) = beacon.index();
        assertGt(index, 150);
    }

    function test_groupManager_DeployerBindsMutableChildrenAndStillUpdatesMembers() public {
        ECDSAVerifier verifier = new ECDSAVerifier(signer, address(this));
        Dominance groupFn = new Dominance(3, 0.1e18, WAD / 2, _groupInitialEma(), address(this));
        GMNormalize groupTransform = new GMNormalize(WAD);

        uint256[] memory initialIndices = new uint256[](2);
        initialIndices[0] = WAD;
        initialIndices[1] = WAD;

        int256[] memory initialZs = new int256[](2);
        GroupManager groupManager = new GroupManager(initialIndices, verifier, groupFn, groupTransform);

        // the deployer (this test, the binder of both CallerBound children) binds them to the manager
        verifier.bind(address(groupManager));
        groupFn.bind(address(groupManager));
        assertEq(verifier.authorizedCaller(), address(groupManager));
        assertEq(groupFn.authorizedCaller(), address(groupManager));

        bytes memory proof;
        bytes memory inputs;
        (proof, inputs) = _signedMeasurement(verifier, _groupPrediction(), 1);

        vm.prank(attacker);
        vm.expectRevert(ICallerBound.UnauthorizedCaller.selector);
        verifier.verify(proof, inputs);

        vm.prank(attacker);
        vm.expectRevert(ICallerBound.UnauthorizedCaller.selector);
        groupFn.zSpaceIndices(initialZs, _groupPrediction());

        IMemberBeacon[] memory members = groupManager.memberBeacons();
        (uint256 before0,) = members[0].index();
        (uint256 before1,) = members[1].index();

        groupManager.update(proof, inputs);

        (uint256 after0,) = members[0].index();
        (uint256 after1,) = members[1].index();
        assertTrue(after0 != before0 || after1 != before1);
    }

    function _singleMeasurement(uint256 value) internal pure returns (uint256[] memory measurement) {
        measurement = new uint256[](1);
        measurement[0] = value;
    }

    function _groupPrediction() internal pure returns (uint256[] memory prediction) {
        prediction = new uint256[](3);
        prediction[0] = 0.2e18;
        prediction[1] = 0.3e18;
        prediction[2] = 0.5e18;
    }

    function _groupInitialEma() internal pure returns (uint256[] memory ema) {
        ema = new uint256[](2);
        ema[0] = WAD;
        ema[1] = WAD;
    }

    function _signedMeasurement(ECDSAVerifier verifier, uint256[] memory measurement, uint256 nonce)
        internal
        view
        returns (bytes memory proof, bytes memory inputs)
    {
        bytes32 digest = verifier.digest(measurement, nonce);
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(signerPk, digest);
        proof = abi.encodePacked(r, s, v);
        inputs = abi.encode(measurement, nonce);
    }
}
