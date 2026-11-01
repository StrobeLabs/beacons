// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { ECDSAVerifier } from "src/verifiers/ECDSA/ECDSAVerifier.sol";
import { ECDSAVerifierFixture } from "../../utils/ECDSAVerifierFixture.sol";
import { signMeasurement, singleton } from "../../utils/Measurements.sol";

contract ECDSAVerifierTest is ECDSAVerifierFixture {
    function test_verify_RevertsOnNonSequentialNonce() public {
        uint256[] memory measurement = singleton(42);

        _verifyWith(verifier, signerPk, measurement, 1);

        (bytes memory sigRepeat, bytes memory inputsRepeat) = signMeasurement(vm, verifier, signerPk, measurement, 1);
        vm.expectRevert(ECDSAVerifier.InvalidNonce.selector);
        verifier.verify(sigRepeat, inputsRepeat);

        (bytes memory sigGap, bytes memory inputsGap) = signMeasurement(vm, verifier, signerPk, measurement, 3);
        vm.expectRevert(ECDSAVerifier.InvalidNonce.selector);
        verifier.verify(sigGap, inputsGap);
    }

    /// @dev Accepting the maximum nonce would make the next nonce overflow.
    function test_verify_RevertsOnFarFutureNonce() public {
        uint256[] memory measurement = singleton(9);
        (bytes memory sig, bytes memory inputs) =
            signMeasurement(vm, verifier, signerPk, measurement, type(uint256).max);

        vm.expectRevert(ECDSAVerifier.InvalidNonce.selector);
        verifier.verify(sig, inputs);
    }

    function test_verify_AcceptsSequentialNonces() public {
        uint256[] memory measurement = singleton(7);

        _verifyWith(verifier, signerPk, measurement, 1);
        _verifyWith(verifier, signerPk, measurement, 2);
        _verifyWith(verifier, signerPk, measurement, 3);

        assertEq(verifier.lastNonce(), 3);
    }
}
