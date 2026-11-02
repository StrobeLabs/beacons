// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { IVerifier } from "./IVerifier.sol";

/// @title IECDSAVerifier
/// @notice Authenticates measurements signed by one immutable ECDSA signer.
/// @dev The EIP-712 domain uses `ECDSAVerifierAdapter`, version `1`, the verifier address, and the chain ID.
/// The verifier accepts consecutive nonces starting at one. Reports include no timestamp or expiry.
/// The signer and relayer control measurement freshness and submission timing.
interface IECDSAVerifier is IVerifier {
    /// @inheritdoc IVerifier
    /// @dev `proof` is the ECDSA signature and `inputs` encodes `(uint256[] measurement, uint256 nonce)`.
    /// The caller must be the bound parent. The signature must recover to {SIGNER}, and the nonce must equal
    /// {lastNonce} plus one. If the parent update reverts, the verifier rolls back the nonce.
    function verify(bytes calldata proof, bytes calldata inputs) external override returns (uint256[] memory);

    /// @notice Returns the EIP-712 measurement type hash.
    /// @return The hash of `Measurement(uint256[] measurement,uint256 nonce)`.
    function MEASUREMENT_TYPEHASH() external view returns (bytes32);

    /// @notice Returns the address authorized to sign measurements.
    /// @return The immutable signer address.
    function SIGNER() external view returns (address);

    /// @notice Returns the last accepted nonce.
    /// @return The last accepted nonce, or zero before the first report.
    function lastNonce() external view returns (uint256);

    /// @notice Returns the EIP-712 domain separator.
    /// @return The domain separator for the verifier on the current chain.
    function domainSeparator() external view returns (bytes32);

    /// @notice Returns the EIP-712 digest to sign for a measurement and nonce.
    /// @param measurement The measurements in the scale the consuming beacon expects.
    /// @param nonce The sequential nonce signed alongside the measurement.
    /// @return The digest that the authorized signer must sign.
    function digest(uint256[] calldata measurement, uint256 nonce) external view returns (bytes32);
}
