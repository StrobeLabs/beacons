// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { ECDSAVerifier } from "src/verifiers/ECDSA/ECDSAVerifier.sol";
import { ECDSAVerifierFixture } from "../../utils/ECDSAVerifierFixture.sol";

contract ECDSAVerifierTest is ECDSAVerifierFixture {
    /// @dev Calls digest() before vm.expectRevert so that verify() is the next external call.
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

    function test_verify_RevertsOnNonSequentialNonce() public {
        uint256[] memory measurement = _singleValueArray(42);

        _verifyWith(verifier, signerPk, measurement, 1);

        (bytes memory sigRepeat, bytes memory inputsRepeat) = _sign(measurement, 1);
        vm.expectRevert(ECDSAVerifier.InvalidNonce.selector);
        verifier.verify(sigRepeat, inputsRepeat);

        (bytes memory sigGap, bytes memory inputsGap) = _sign(measurement, 3);
        vm.expectRevert(ECDSAVerifier.InvalidNonce.selector);
        verifier.verify(sigGap, inputsGap);
    }

    /// @dev Accepting the maximum nonce would make the next nonce overflow.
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

    function _singleValueArray(uint256 value) internal pure returns (uint256[] memory values) {
        values = new uint256[](1);
        values[0] = value;
    }
}
