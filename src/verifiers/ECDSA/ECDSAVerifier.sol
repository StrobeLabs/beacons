// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import {ECDSA} from "@solady/src/utils/ECDSA.sol";
import {EIP712} from "@solady/src/utils/EIP712.sol";

import {CallerBound} from "../../core/base/CallerBound.sol";
import {IVerifier} from "../../interfaces/IVerifier.sol";

/// @title ECDSAVerifier
/// @notice A verifier that checks if a measurement was signed by a designated signer.
/// @dev FRESHNESS MODEL: sequencing is nonce-based, not time-based. The signed payload
///      (`Measurement(uint256[] measurement, uint256 nonce)`) carries no timestamp, expiry, or
///      max-age, so signed reports do NOT expire on-chain: any not-yet-consumed next nonce stays
///      valid and can be submitted at any later time. Freshness is therefore an operational
///      guarantee, enforced by the signer/relayer's submission policy and by downstream consumers
///      (e.g. beacon staleness checks), not by this verifier.
contract ECDSAVerifier is CallerBound, EIP712, IVerifier {
    /// @notice Thrown when the recovered signer does not match the designated signer.
    error InvalidSigner();

    /// @notice Thrown when the signed nonce is not exactly the last accepted nonce + 1.
    error InvalidNonce();

    /// @notice The EIP-712 typehash for data that is signed by the signer.
    /// @dev Canonical EIP-712 encodeType (no spaces) so standard `eth_signTypedData` tooling matches.
    bytes32 public constant MEASUREMENT_TYPEHASH = keccak256("Measurement(uint256[] measurement,uint256 nonce)");

    /// @notice The address authorized to sign measurements.
    address public immutable SIGNER;

    /// @notice The last accepted nonce. Nonces must be exactly sequential (lastNonce + 1), giving
    ///         single-use, strict ordering, and gap-free path integrity for the path-dependent beacons
    ///         this verifier feeds. Nonces are 1-based. Requiring +1 (rather than any strictly greater
    ///         nonce) also avoids a far-future nonce permanently bricking updates.
    uint256 public lastNonce;

    /// @dev `binder` is the only address allowed to call bind().
    constructor(address _signer, address binder) CallerBound(binder) {
        SIGNER = _signer;
    }

    /// @inheritdoc EIP712
    function _domainNameAndVersion() internal pure override returns (string memory name, string memory version) {
        name = "ECDSAVerifierAdapter";
        version = "1";
    }

    /// @inheritdoc IVerifier
    /// @dev The proof is the ECDSA signature. Replay/ordering is enforced by requiring an exactly
    ///      sequential nonce (lastNonce + 1); only signer-authorized messages advance `lastNonce`.
    function verify(bytes calldata proof, bytes calldata inputs) external returns (uint256[] memory measurement) {
        _checkAuthorizedCaller();

        uint256 nonce;
        (measurement, nonce) = abi.decode(inputs, (uint256[], uint256));

        // this will revert if the signature is invalid
        address recoveredSigner = ECDSA.recoverCalldata(_digest(measurement, nonce), proof);
        if (recoveredSigner != SIGNER) revert InvalidSigner();

        // require the next sequential nonce: gives single-use + strict ordering with no gaps, and a
        // far-future nonce cannot be jumped to (which would otherwise brick all future updates)
        if (nonce != lastNonce + 1) revert InvalidNonce();
        lastNonce = nonce;
    }

    /// @notice Returns the EIP-712 domain separator.
    /// @return The EIP-712 domain separator.
    function domainSeparator() external view returns (bytes32) {
        return _domainSeparator();
    }

    /// @notice Returns the EIP-712 digest for a given measurement.
    /// @param measurement The measurement to generate the digest for.
    /// @param nonce The nonce signed alongside the measurement.
    /// @return The EIP-712 digest.
    function digest(uint256[] calldata measurement, uint256 nonce) external view returns (bytes32) {
        return _digest(measurement, nonce);
    }

    /// @dev Computes the EIP-712 digest, hashing the `uint256[] measurement` field per EIP-712 array
    ///      rules (keccak256 of the tightly packed elements) so standard signing tooling matches.
    function _digest(uint256[] memory measurement, uint256 nonce) private view returns (bytes32) {
        bytes32 structHash =
            keccak256(abi.encode(MEASUREMENT_TYPEHASH, keccak256(abi.encodePacked(measurement)), nonce));
        return _hashTypedData(structHash);
    }
}
