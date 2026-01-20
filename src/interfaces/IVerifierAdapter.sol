// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

/// @title IVerifierAdapter
/// @notice Interface that verifier adapters implement.
interface IVerifierAdapter {
    /// @notice Thrown when a proof has already been used to update the index.
    error ProofReuse();

    /// @notice Decodes and verifies an encoded proof and inputs pair. If valid, it extracts and returns a measurement.
    /// @dev This function should revert if the proof and inputs pair is invalid.
    /// @param proof The proof of valid index update
    /// @param inputs The corresponding inputs, usually containing a measurement
    /// @return measurement A measurement that can be used to help update a beacon's index.
    /// @dev The format to pass proof and inputs is determined by the verifier adapter implementation.
    function verify(bytes calldata proof, bytes calldata inputs) external returns (uint256 measurement);

    /// @notice Returns the address of the verifier this adapter wraps.
    /// @return verifier The address of the verifier.
    function verifier() external view returns (address);
}
