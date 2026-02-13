// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import {IGroupVerifierAdapter} from "../../src/interfaces/IGroupVerifierAdapter.sol";
import {ECDSAGroupVerifierAdapter} from "../../src/verifiers/ECDSA/ECDSAGroupVerifierAdapter.sol";
import {Test} from "forge-std/Test.sol";

contract ECDSAGroupVerifierAdapterTest is Test {
    uint256 constant WAD = 1e18;

    address public signer;
    uint256 public signerPk;
    ECDSAGroupVerifierAdapter public verifier;

    function setUp() public {
        (signer, signerPk) = makeAddrAndKey("signer");
        verifier = new ECDSAGroupVerifierAdapter(signer);
    }

    function test_verifyGroup_validSignature() public {
        uint256[] memory measurements = new uint256[](3);
        measurements[0] = 0.5e18;
        measurements[1] = 0.3e18;
        measurements[2] = 0.2e18;
        uint256 nonce = 1;

        bytes32 digest = verifier.digest(measurements, nonce);
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(signerPk, digest);
        bytes memory signature = abi.encodePacked(r, s, v);
        bytes memory inputs = abi.encode(measurements, nonce);

        uint256[] memory recovered = verifier.verifyGroup(signature, inputs);

        assertEq(recovered.length, 3);
        assertEq(recovered[0], measurements[0]);
        assertEq(recovered[1], measurements[1]);
        assertEq(recovered[2], measurements[2]);
    }

    function test_verifyGroup_multipleVerifications() public {
        uint256[] memory measurements1 = new uint256[](2);
        measurements1[0] = 0.6e18;
        measurements1[1] = 0.4e18;

        uint256[] memory measurements2 = new uint256[](2);
        measurements2[0] = 0.3e18;
        measurements2[1] = 0.7e18;

        // First verification
        bytes32 digest1 = verifier.digest(measurements1, 1);
        (uint8 v1, bytes32 r1, bytes32 s1) = vm.sign(signerPk, digest1);
        bytes memory signature1 = abi.encodePacked(r1, s1, v1);
        bytes memory inputs1 = abi.encode(measurements1, uint256(1));

        uint256[] memory recovered1 = verifier.verifyGroup(signature1, inputs1);
        assertEq(recovered1[0], measurements1[0]);
        assertEq(recovered1[1], measurements1[1]);

        // Second verification with different nonce
        bytes32 digest2 = verifier.digest(measurements2, 2);
        (uint8 v2, bytes32 r2, bytes32 s2) = vm.sign(signerPk, digest2);
        bytes memory signature2 = abi.encodePacked(r2, s2, v2);
        bytes memory inputs2 = abi.encode(measurements2, uint256(2));

        uint256[] memory recovered2 = verifier.verifyGroup(signature2, inputs2);
        assertEq(recovered2[0], measurements2[0]);
        assertEq(recovered2[1], measurements2[1]);
    }

    function test_verifyGroup_revert_invalidSigner() public {
        (address invalidSigner, uint256 invalidSignerPk) = makeAddrAndKey("invalidSigner");
        vm.assume(invalidSigner != signer);

        uint256[] memory measurements = new uint256[](2);
        measurements[0] = 0.5e18;
        measurements[1] = 0.5e18;

        bytes32 digest = verifier.digest(measurements, 1);
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(invalidSignerPk, digest);
        bytes memory signature = abi.encodePacked(r, s, v);
        bytes memory inputs = abi.encode(measurements, uint256(1));

        vm.expectRevert(ECDSAGroupVerifierAdapter.InvalidSigner.selector);
        verifier.verifyGroup(signature, inputs);
    }

    function test_verifyGroup_revert_proofReplay() public {
        uint256[] memory measurements = new uint256[](2);
        measurements[0] = 0.5e18;
        measurements[1] = 0.5e18;

        bytes32 digest = verifier.digest(measurements, 1);
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(signerPk, digest);
        bytes memory signature = abi.encodePacked(r, s, v);
        bytes memory inputs = abi.encode(measurements, uint256(1));

        // First verification succeeds
        verifier.verifyGroup(signature, inputs);

        // Second verification with same proof should fail
        vm.expectRevert(IGroupVerifierAdapter.ProofReuse.selector);
        verifier.verifyGroup(signature, inputs);
    }

    function test_verifyGroup_revert_invalidMeasurementsSum() public {
        uint256[] memory measurements = new uint256[](2);
        measurements[0] = 0.5e18;
        measurements[1] = 0.4e18; // Sum != WAD

        bytes32 digest = verifier.digest(measurements, 1);
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(signerPk, digest);
        bytes memory signature = abi.encodePacked(r, s, v);
        bytes memory inputs = abi.encode(measurements, uint256(1));

        vm.expectRevert(ECDSAGroupVerifierAdapter.InvalidMeasurementsSum.selector);
        verifier.verifyGroup(signature, inputs);
    }

    function test_verifyGroup_revert_emptyMeasurements() public {
        uint256[] memory measurements = new uint256[](0);

        bytes32 digest = verifier.digest(measurements, 1);
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(signerPk, digest);
        bytes memory signature = abi.encodePacked(r, s, v);
        bytes memory inputs = abi.encode(measurements, uint256(1));

        vm.expectRevert(ECDSAGroupVerifierAdapter.EmptyMeasurements.selector);
        verifier.verifyGroup(signature, inputs);
    }

    function test_verifier_returnsAdapterAddress() public view {
        assertEq(verifier.verifier(), address(verifier));
    }

    function test_domainSeparator() public view {
        bytes32 separator = verifier.domainSeparator();
        assertNotEq(separator, bytes32(0));
    }

    function testFuzz_verifyGroup_variableClassCount(uint8 classCount) public {
        classCount = uint8(bound(classCount, 1, 16));

        uint256[] memory measurements = new uint256[](classCount);
        uint256 remaining = WAD;

        for (uint256 i = 0; i < uint256(classCount) - 1; i++) {
            measurements[i] = remaining / (uint256(classCount) - i);
            remaining -= measurements[i];
        }
        measurements[classCount - 1] = remaining;

        bytes32 digest = verifier.digest(measurements, 1);
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(signerPk, digest);
        bytes memory signature = abi.encodePacked(r, s, v);
        bytes memory inputs = abi.encode(measurements, uint256(1));

        uint256[] memory recovered = verifier.verifyGroup(signature, inputs);

        assertEq(recovered.length, classCount);
        for (uint256 i = 0; i < classCount; i++) {
            assertEq(recovered[i], measurements[i]);
        }
    }
}
