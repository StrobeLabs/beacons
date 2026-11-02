// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { ECDSAVerifier } from "src/verifiers/ECDSA/ECDSAVerifier.sol";
import { BaseTest } from "../BaseTest.sol";

abstract contract ECDSAVerifierFixture is BaseTest {
    ECDSAVerifier public verifier;

    function setUp() public {
        verifier = new ECDSAVerifier(signer, address(this));
        verifier.bind(address(this));
    }

    /// @dev Signs the measurement and nonce, then submits the report to the target verifier.
    function _verifyWith(
        ECDSAVerifier target,
        uint256 pk,
        uint256[] memory measurement,
        uint256 nonce
    )
        internal
        returns (uint256[] memory)
    {
        (bytes memory signature, bytes memory inputs) = signMeasurement(target, pk, measurement, nonce);
        return target.verify(signature, inputs);
    }
}
