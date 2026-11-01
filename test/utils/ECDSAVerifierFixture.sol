// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { Test } from "forge-std/Test.sol";
import { ECDSAVerifier } from "src/verifiers/ECDSA/ECDSAVerifier.sol";
import { signMeasurement } from "./Measurements.sol";

abstract contract ECDSAVerifierFixture is Test {
    address public signer;
    uint256 public signerPk;
    ECDSAVerifier public verifier;

    function setUp() public {
        (signer, signerPk) = makeAddrAndKey("signer");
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
        (bytes memory signature, bytes memory inputs) = signMeasurement(vm, target, pk, measurement, nonce);
        return target.verify(signature, inputs);
    }
}
