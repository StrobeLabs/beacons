// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { ECDSA } from "solady/src/utils/ECDSA.sol";
import { EIP712 } from "solady/src/utils/EIP712.sol";

import { IECDSAVerifier } from "../../interfaces/IECDSAVerifier.sol";

import { CallerBound } from "../../core/base/CallerBound.sol";

/// @title ECDSAVerifier
/// @notice Verifies signed measurements for the bound caller.
contract ECDSAVerifier is CallerBound, EIP712, IECDSAVerifier {
    /// @notice The signature recovers to an address other than SIGNER.
    error InvalidSigner();

    /// @notice The signed nonce differs from lastNonce + 1.
    error InvalidNonce();

    /// @inheritdoc IECDSAVerifier
    bytes32 public constant override MEASUREMENT_TYPEHASH =
        keccak256("Measurement(uint256[] measurement,uint256 nonce)");

    /// @inheritdoc IECDSAVerifier
    address public immutable override SIGNER;

    /// @inheritdoc IECDSAVerifier
    uint256 public override lastNonce;

    /*//////////////////////////////////////////////////////////////////////////
                                   CONSTRUCTOR
    //////////////////////////////////////////////////////////////////////////*/

    /// @notice Sets the signer and the address that can bind the verifier.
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

        address recoveredSigner = ECDSA.recoverCalldata(_digest(measurement, nonce), proof);
        require(recoveredSigner == SIGNER, InvalidSigner());

        // Skipping a report would change the sequence of inputs to the beacon.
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

    /// @dev EIP-712 encodes a uint256 array field as the hash of its concatenated 32-byte elements.
    function _digest(uint256[] memory measurement, uint256 nonce) private view returns (bytes32) {
        bytes32 structHash =
            keccak256(abi.encode(MEASUREMENT_TYPEHASH, keccak256(abi.encodePacked(measurement)), nonce));
        return _hashTypedData(structHash);
    }
}
