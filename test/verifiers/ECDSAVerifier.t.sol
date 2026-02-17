// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import {ECDSAVerifier} from "../../src/verifiers/ECDSA/ECDSAVerifier.sol";
import {Test} from "forge-std/Test.sol";

contract ECDSAVerifierTest is Test {
    address public signer;
    uint256 public signerPk;
    ECDSAVerifier public verifier;

    function setUp() public {
        (signer, signerPk) = makeAddrAndKey("signer");
        verifier = new ECDSAVerifier(signer);
    }

    function testFuzz_verify(
        uint256[] calldata measurement1,
        uint256 nonce1,
        uint256[] calldata measurement2,
        uint256 nonce2
    ) public {
        vm.assume(nonce1 != nonce2);

        bytes32 digest1 = verifier.digest(measurement1, nonce1);
        (uint8 v1, bytes32 r1, bytes32 s1) = vm.sign(signerPk, digest1);
        bytes memory signature1 = abi.encodePacked(r1, s1, v1);
        bytes memory encodedInputs1 = abi.encode(measurement1, nonce1);

        bytes32 digest2 = verifier.digest(measurement2, nonce2);
        (uint8 v2, bytes32 r2, bytes32 s2) = vm.sign(signerPk, digest2);
        bytes memory signature2 = abi.encodePacked(r2, s2, v2);
        bytes memory encodedInputs2 = abi.encode(measurement2, nonce2);

        uint256[] memory recoveredMeasurement1 = verifier.verify(signature1, encodedInputs1);
        assertEq(recoveredMeasurement1, measurement1);

        uint256[] memory recoveredMeasurement2 = verifier.verify(signature2, encodedInputs2);
        assertEq(recoveredMeasurement2, measurement2);
    }

    function testFuzz_verify_Reverts_InvalidSigner(
        string memory invalidSignerSeed,
        uint256[] calldata measurement,
        uint256 nonce
    ) public {
        (address invalidSigner, uint256 invalidSignerPk) = makeAddrAndKey(invalidSignerSeed);
        vm.assume(invalidSigner != signer);

        bytes32 digest = verifier.digest(measurement, nonce);
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(invalidSignerPk, digest);

        bytes memory signature = abi.encodePacked(r, s, v);
        bytes memory encodedInputs = abi.encode(measurement, nonce);

        vm.expectRevert(ECDSAVerifier.InvalidSigner.selector);
        verifier.verify(signature, encodedInputs);
    }

    function testFuzz_verify_Reverts_ProofReplay(uint256[] calldata measurement, uint256 nonce) public {
        bytes32 digest = verifier.digest(measurement, nonce);
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(signerPk, digest);

        bytes memory signature = abi.encodePacked(r, s, v);
        bytes memory encodedInputs = abi.encode(measurement, nonce);

        uint256[] memory recoveredMeasurement = verifier.verify(signature, encodedInputs);
        assertEq(recoveredMeasurement, measurement);

        vm.expectRevert(ECDSAVerifier.ProofReplay.selector);
        verifier.verify(signature, encodedInputs);
    }

    function testFuzz_verify_Reverts_CrossContractReuse(uint256[] calldata measurement, uint256 nonce) public {
        bytes32 digest = verifier.digest(measurement, nonce);
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(signerPk, digest);

        bytes memory signature = abi.encodePacked(r, s, v);
        bytes memory encodedInputs = abi.encode(measurement, nonce);

        uint256[] memory recoveredMeasurement = verifier.verify(signature, encodedInputs);
        assertEq(recoveredMeasurement, measurement);

        ECDSAVerifier duplicateVerifier = new ECDSAVerifier(signer);

        vm.expectRevert(ECDSAVerifier.InvalidSigner.selector);
        duplicateVerifier.verify(signature, encodedInputs);
    }
}
