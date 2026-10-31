// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { ECDSA } from "solady/src/utils/ECDSA.sol";
import { EIP712 } from "solady/src/utils/EIP712.sol";

import { IECDSAVerifier } from "../../interfaces/IECDSAVerifier.sol";

import { CallerBound } from "../../core/base/CallerBound.sol";

/// @title ECDSAVerifier
/// @notice See the documentation in {IECDSAVerifier}.
contract ECDSAVerifier is CallerBound, EIP712, IECDSAVerifier {
    /// @notice Thrown when the recovered signer does not match the designated signer.
    error InvalidSigner();

    /// @notice Thrown when the signed nonce is not exactly the last accepted nonce + 1.
    error InvalidNonce();

    /// @inheritdoc IECDSAVerifier
    /// @dev Canonical EIP-712 encodeType (no spaces) so standard `eth_signTypedData` tooling matches.
    bytes32 public constant override MEASUREMENT_TYPEHASH =
        keccak256("Measurement(uint256[] measurement,uint256 nonce)");

    /// @inheritdoc IECDSAVerifier
    address public immutable override SIGNER;

    /// @inheritdoc IECDSAVerifier
    /// @dev Nonces must be exactly sequential (lastNonce + 1), giving
    /// single-use, strict ordering, and gap-free path integrity for the path-dependent beacons
    /// this verifier feeds. Nonces are 1-based. Requiring +1 (rather than any strictly greater
    /// nonce) also avoids a far-future nonce permanently bricking updates.
    uint256 public override lastNonce;

    /*//////////////////////////////////////////////////////////////////////////
                                   CONSTRUCTOR
    //////////////////////////////////////////////////////////////////////////*/

    /// @notice Initializes ECDSAVerifier configuration.
    /// @dev `binder` is the only address allowed to call bind().
    /// @param signer The immutable address authorized to sign measurements.
    /// @param binder The address permitted to bind this component to its parent.
    constructor(address signer, address binder) CallerBound(binder) {
        SIGNER = signer;
    }

    /*//////////////////////////////////////////////////////////////////////////
                                   VERIFICATION
    //////////////////////////////////////////////////////////////////////////*/

    /// @inheritdoc IECDSAVerifier
    function verify(
        bytes calldata proof,
        bytes calldata inputs
    )
        external
        override
        returns (uint256[] memory measurement)
    {
        _checkAuthorizedCaller();

        uint256 nonce;
        (measurement, nonce) = abi.decode(inputs, (uint256[], uint256));

        // this will revert if the signature is invalid
        address recoveredSigner = ECDSA.recoverCalldata(_digest(measurement, nonce), proof);
        require(recoveredSigner == SIGNER, InvalidSigner());

        // require the next sequential nonce: gives single-use + strict ordering with no gaps, and a
        // far-future nonce cannot be jumped to (which would otherwise brick all future updates)
        require(nonce == lastNonce + 1, InvalidNonce());
        lastNonce = nonce;
    }

    /// @inheritdoc IECDSAVerifier
    function domainSeparator() external view override returns (bytes32) {
        return _domainSeparator();
    }

    /// @inheritdoc IECDSAVerifier
    function digest(uint256[] calldata measurement, uint256 nonce) external view override returns (bytes32) {
        return _digest(measurement, nonce);
    }

    /*//////////////////////////////////////////////////////////////////////////
                                     INTERNAL
    //////////////////////////////////////////////////////////////////////////*/

    /// @inheritdoc EIP712
    function _domainNameAndVersion() internal pure override returns (string memory name, string memory version) {
        name = "ECDSAVerifierAdapter";
        version = "1";
    }

    /// @dev Computes the EIP-712 digest, hashing the `uint256[] measurement` field per EIP-712 array
    /// rules (keccak256 of the tightly packed elements) so standard signing tooling matches.
    function _digest(uint256[] memory measurement, uint256 nonce) private view returns (bytes32) {
        bytes32 structHash =
            keccak256(abi.encode(MEASUREMENT_TYPEHASH, keccak256(abi.encodePacked(measurement)), nonce));
        return _hashTypedData(structHash);
    }
}
