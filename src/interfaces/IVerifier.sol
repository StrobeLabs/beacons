// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

/// @title IVerifier
/// @notice Authenticates inputs and returns their measurements.
interface IVerifier {
    /// @notice The verifier has already accepted this proof.
    error ProofReuse();

    /// @notice Verifies the proof against its inputs and returns the authenticated measurements.
    /// @dev Implementations should revert on an invalid proof or invalid inputs.
    /// @param proof The proof of valid inputs.
    /// @param inputs The encoded inputs the proof authenticates.
    /// @return measurement The authenticated measurements.
    function verify(bytes calldata proof, bytes calldata inputs) external returns (uint256[] memory);
}
