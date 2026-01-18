// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

/// @title IVerifierAdapter
/// @notice Interface that verifier adapters implement.
interface IVerifierAdapter {
    /// @notice Decodes and verifies an encoded proof and inputs pair. If valid, it extracts and returns a measurement.
    /// @dev This function should revert if the proof and inputs pair is invalid.
    /// @param encodedProof The encoded proof of valid index update e.g. abi.encode(proof).
    /// @param encodedInputs The corresponding encoded inputs, usually containing a measurement e.g. abi.encode(inputs).
    /// @return measurement A measurement that can be used to help update a beacon's index.
    function verify(bytes calldata encodedProof, bytes calldata encodedInputs) external returns (uint256 measurement);
}
