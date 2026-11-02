// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { IVerifier } from "../../interfaces/IVerifier.sol";

import { IdentityBeacon } from "./IdentityBeacon.sol";

/// @title IdentityBeaconFactory
/// @notice Deploys identity beacons with a caller-supplied verifier.
contract IdentityBeaconFactory {
    /// @notice Deploys an identity beacon with the given verifier and initial index.
    /// @param verifier The verifier for future measurements.
    /// @param initialIndex The index until the first update.
    /// @return beacon The deployed beacon.
    function createBeacon(IVerifier verifier, uint256 initialIndex) external returns (IdentityBeacon) {
        return new IdentityBeacon(verifier, initialIndex);
    }
}
