// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

/// @title IVerifier
/// @notice Interface for verifiers that validate proofs and extract measurement data.
interface IVerifier {
    /// @notice Thrown when a proof has already been used.
    error ProofReuse();

    /// @notice Decodes and verifies a proof and inputs pair. If valid, it extracts measurement data.
    /// @dev This function should revert if the proof and inputs pair is invalid.
    /// @param proof The proof of valid inputs.
    /// @param inputs The corresponding inputs, usually containing data to help calculate new state.
    /// @return measurement Measurement data that can be used to update state.
    function verify(bytes calldata proof, bytes calldata inputs) external returns (uint256[] memory);
}
