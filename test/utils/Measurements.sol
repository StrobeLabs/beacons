// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { Vm } from "forge-std/Vm.sol";
import { ECDSAVerifier } from "src/verifiers/ECDSA/ECDSAVerifier.sol";

function singleton(uint256 value) pure returns (uint256[] memory measurement) {
    measurement = new uint256[](1);
    measurement[0] = value;
}

function signMeasurement(
    Vm vm,
    ECDSAVerifier verifier,
    uint256 signerPk,
    uint256[] memory measurement,
    uint256 nonce
)
    view
    returns (bytes memory signature, bytes memory inputs)
{
    (uint8 v, bytes32 r, bytes32 s) = vm.sign(signerPk, verifier.digest(measurement, nonce));
    signature = abi.encodePacked(r, s, v);
    inputs = abi.encode(measurement, nonce);
}
