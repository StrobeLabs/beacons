// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

/// @title IGroupVerifierAdapter
/// @notice Interface for adapters that verify proofs and return multiple measurements
/// @dev Returns measurement array (class probabilities) from verified proof
interface IGroupVerifierAdapter {
    /// @notice Thrown when a proof has already been used (replay attack prevention)
    error ProofReuse();

    /// @notice Verifies a proof and returns measurements for all classes
    /// @param proof The proof data (e.g., ECDSA signature)
    /// @param inputs The encoded inputs containing measurement values and nonce
    /// @return measurements Array of measurement values per class (WAD scale)
    function verifyGroup(bytes calldata proof, bytes calldata inputs) external returns (uint256[] memory measurements);

    /// @notice Returns the address of the underlying verifier (e.g., signer address for ECDSA)
    /// @return verifierAddress The verifier address
    function verifier() external view returns (address verifierAddress);
}
