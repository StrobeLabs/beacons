// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { ICallerBound } from "src/interfaces/ICallerBound.sol";
import { ECDSAVerifier } from "src/verifiers/ECDSA/ECDSAVerifier.sol";
import { ECDSAVerifierFixture } from "../../utils/ECDSAVerifierFixture.sol";
import { signMeasurement } from "../../utils/Measurements.sol";

contract ECDSAVerifierFuzzTest is ECDSAVerifierFixture {
    function testFuzz_verify(uint256[] calldata measurement1, uint256[] calldata measurement2) public {
        assertEq(_verifyWith(verifier, signerPk, measurement1, 1), measurement1);
        assertEq(_verifyWith(verifier, signerPk, measurement2, 2), measurement2);
        assertEq(verifier.lastNonce(), 2);
    }

    function testFuzz_verify_Reverts_InvalidSigner(
        string memory invalidSignerSeed,
        uint256[] calldata measurement,
        uint256 nonce
    )
        public
    {
        (, uint256 invalidSignerPk) = makeAddrAndKey(invalidSignerSeed);
        vm.assume(invalidSignerPk != signerPk);

        (bytes memory signature, bytes memory inputs) =
            signMeasurement(vm, verifier, invalidSignerPk, measurement, nonce);

        vm.expectRevert(ECDSAVerifier.InvalidSigner.selector);
        verifier.verify(signature, inputs);
    }

    function testFuzz_verify_Reverts_InvalidNonceOnReplay(uint256[] calldata measurement) public {
        (bytes memory signature, bytes memory encodedInputs) = signMeasurement(vm, verifier, signerPk, measurement, 1);

        assertEq(verifier.verify(signature, encodedInputs), measurement);

        vm.expectRevert(ECDSAVerifier.InvalidNonce.selector);
        verifier.verify(signature, encodedInputs);
    }

    function testFuzz_verify_Reverts_CrossContractReuse(uint256[] calldata measurement) public {
        (bytes memory signature, bytes memory encodedInputs) = signMeasurement(vm, verifier, signerPk, measurement, 1);

        assertEq(verifier.verify(signature, encodedInputs), measurement);

        // Each verifier address has its own signing domain.
        ECDSAVerifier duplicateVerifier = new ECDSAVerifier(signer, address(this));
        duplicateVerifier.bind(address(this));

        vm.expectRevert(ECDSAVerifier.InvalidSigner.selector);
        duplicateVerifier.verify(signature, encodedInputs);
    }

    function testFuzz_digest_MatchesEip712Encoding(uint256[] calldata measurement, uint256 nonce) public view {
        bytes32 structHash =
            keccak256(abi.encode(verifier.MEASUREMENT_TYPEHASH(), keccak256(abi.encodePacked(measurement)), nonce));
        bytes32 expected = keccak256(abi.encodePacked("\x19\x01", verifier.domainSeparator(), structHash));

        assertEq(verifier.digest(measurement, nonce), expected);
    }

    function test_verify_Reverts_WhenCallerIsNotAuthorized(uint256[] calldata measurement, uint256 nonce) public {
        ECDSAVerifier unboundVerifier = new ECDSAVerifier(signer, address(this));

        (bytes memory signature, bytes memory inputs) =
            signMeasurement(vm, unboundVerifier, signerPk, measurement, nonce);

        vm.expectRevert(ICallerBound.UnauthorizedCaller.selector);
        unboundVerifier.verify(signature, inputs);
    }

    function test_bind_Reverts_WhenCalledTwice(address otherCaller) public {
        vm.assume(otherCaller != address(0));
        vm.assume(otherCaller != address(this));

        vm.expectRevert(ICallerBound.AlreadyBound.selector);
        verifier.bind(otherCaller);
    }
}
