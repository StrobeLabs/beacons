// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { ICallerBound } from "../../src/interfaces/ICallerBound.sol";
import { ECDSAVerifier } from "../../src/verifiers/ECDSA/ECDSAVerifier.sol";
import { Test } from "forge-std/Test.sol";

contract ECDSAVerifierTest is Test {
    address public signer;
    uint256 public signerPk;
    ECDSAVerifier public verifier;

    function setUp() public {
        (signer, signerPk) = makeAddrAndKey("signer");
        verifier = new ECDSAVerifier(signer, address(this));
        verifier.bind(address(this));
    }

    /// @dev Signs `measurement`/`nonce` with the given key and submits it to `target`.
    function _verifyWith(
        ECDSAVerifier target,
        uint256 pk,
        uint256[] memory measurement,
        uint256 nonce
    )
        internal
        returns (uint256[] memory)
    {
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(pk, target.digest(measurement, nonce));
        return target.verify(abi.encodePacked(r, s, v), abi.encode(measurement, nonce));
    }

    /// @dev Pre-builds (signature, encodedInputs) so verify() can be the immediate next call under
    /// vm.expectRevert (the digest() view call happens here, before expectRevert).
    function _sign(
        uint256[] memory measurement,
        uint256 nonce
    )
        internal
        view
        returns (bytes memory signature, bytes memory encodedInputs)
    {
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(signerPk, verifier.digest(measurement, nonce));
        signature = abi.encodePacked(r, s, v);
        encodedInputs = abi.encode(measurement, nonce);
    }

    function testFuzz_verify(uint256[] calldata measurement1, uint256[] calldata measurement2) public {
        // nonces are 1-based and must be exactly sequential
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

        (uint8 v, bytes32 r, bytes32 s) = vm.sign(invalidSignerPk, verifier.digest(measurement, nonce));

        vm.expectRevert(ECDSAVerifier.InvalidSigner.selector);
        verifier.verify(abi.encodePacked(r, s, v), abi.encode(measurement, nonce));
    }

    function testFuzz_verify_Reverts_InvalidNonceOnReplay(uint256[] calldata measurement) public {
        bytes32 digest = verifier.digest(measurement, 1);
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(signerPk, digest);
        bytes memory signature = abi.encodePacked(r, s, v);
        bytes memory encodedInputs = abi.encode(measurement, 1);

        assertEq(verifier.verify(signature, encodedInputs), measurement);

        // resubmitting the same (signature, nonce) is no longer the next sequential nonce
        vm.expectRevert(ECDSAVerifier.InvalidNonce.selector);
        verifier.verify(signature, encodedInputs);
    }

    function test_verify_RevertsOnNonSequentialNonce() public {
        uint256[] memory measurement = _singleValueArray(42);

        // accept the first sequential nonce (1), so lastNonce == 1
        _verifyWith(verifier, signerPk, measurement, 1);

        // a repeated nonce (1) is not the next sequential (2)
        (bytes memory sigRepeat, bytes memory inputsRepeat) = _sign(measurement, 1);
        vm.expectRevert(ECDSAVerifier.InvalidNonce.selector);
        verifier.verify(sigRepeat, inputsRepeat);

        // a gap (3 instead of 2) is rejected
        (bytes memory sigGap, bytes memory inputsGap) = _sign(measurement, 3);
        vm.expectRevert(ECDSAVerifier.InvalidNonce.selector);
        verifier.verify(sigGap, inputsGap);
    }

    /// @dev A far-future nonce cannot be jumped to (the engineer's concern: jumping to type(uint256).max
    /// under a strictly-increasing check would brick all future updates). Sequential nonces prevent it.
    function test_verify_RevertsOnFarFutureNonce() public {
        uint256[] memory measurement = _singleValueArray(9);
        (bytes memory sig, bytes memory inputs) = _sign(measurement, type(uint256).max);

        vm.expectRevert(ECDSAVerifier.InvalidNonce.selector);
        verifier.verify(sig, inputs);
    }

    function test_verify_AcceptsSequentialNonces() public {
        uint256[] memory measurement = _singleValueArray(7);

        _verifyWith(verifier, signerPk, measurement, 1);
        _verifyWith(verifier, signerPk, measurement, 2);
        _verifyWith(verifier, signerPk, measurement, 3);

        assertEq(verifier.lastNonce(), 3);
    }

    function testFuzz_verify_Reverts_CrossContractReuse(uint256[] calldata measurement) public {
        bytes32 digest = verifier.digest(measurement, 1);
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(signerPk, digest);
        bytes memory signature = abi.encodePacked(r, s, v);
        bytes memory encodedInputs = abi.encode(measurement, 1);

        assertEq(verifier.verify(signature, encodedInputs), measurement);

        // a signature over this verifier's domain does not validate on another instance (different domain)
        ECDSAVerifier duplicateVerifier = new ECDSAVerifier(signer, address(this));
        duplicateVerifier.bind(address(this));

        vm.expectRevert(ECDSAVerifier.InvalidSigner.selector);
        duplicateVerifier.verify(signature, encodedInputs);
    }

    /// @dev M-20: the contract digest must match a standard EIP-712 digest with array-field hashing.
    function testFuzz_digest_MatchesEip712Encoding(uint256[] calldata measurement, uint256 nonce) public view {
        bytes32 structHash =
            keccak256(abi.encode(verifier.MEASUREMENT_TYPEHASH(), keccak256(abi.encodePacked(measurement)), nonce));
        bytes32 expected = keccak256(abi.encodePacked("\x19\x01", verifier.domainSeparator(), structHash));

        assertEq(verifier.digest(measurement, nonce), expected);
    }

    function test_verify_Reverts_WhenCallerIsNotAuthorized(uint256[] calldata measurement, uint256 nonce) public {
        ECDSAVerifier unboundVerifier = new ECDSAVerifier(signer, address(this));

        bytes32 digest = unboundVerifier.digest(measurement, nonce);
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(signerPk, digest);

        vm.expectRevert(ICallerBound.UnauthorizedCaller.selector);
        unboundVerifier.verify(abi.encodePacked(r, s, v), abi.encode(measurement, nonce));
    }

    function test_bind_Reverts_WhenCalledTwice(address otherCaller) public {
        vm.assume(otherCaller != address(0));
        vm.assume(otherCaller != address(this));

        vm.expectRevert(ICallerBound.AlreadyBound.selector);
        verifier.bind(otherCaller);
    }

    function _singleValueArray(uint256 value) internal pure returns (uint256[] memory values) {
        values = new uint256[](1);
        values[0] = value;
    }
}
