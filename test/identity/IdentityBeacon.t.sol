// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import {IdentityBeacon} from "../../src/core/identity/IdentityBeacon.sol";
import {IVerifier} from "../../src/interfaces/IVerifier.sol";
import {Test} from "forge-std/Test.sol";

/// @notice H-01 end-to-end: a beacon update must attribute the elapsed interval to the value that was
/// active during it (the previous index), not to the newly written value.
contract IdentityBeaconTwapTest is Test {
    function _singleValue(uint256 value) internal pure returns (uint256[] memory arr) {
        arr = new uint256[](1);
        arr[0] = value;
    }

    function test_IndexWithTimestamp_TracksLastAcceptedUpdate() public {
        uint256 t0 = 1_000_000;
        vm.warp(t0);
        IdentityBeacon beacon = new IdentityBeacon(new MockIdentityVerifier(), 100);

        (uint256 index, uint256 updatedAt) = beacon.indexWithTimestamp();
        assertEq(index, 100);
        assertEq(updatedAt, t0);

        vm.warp(t0 + 1 days);
        beacon.update("", abi.encode(_singleValue(200)));

        (index, updatedAt) = beacon.indexWithTimestamp();
        assertEq(index, 200);
        assertEq(updatedAt, t0 + 1 days);
    }

    function test_Twap_WeightsPreviousIndexOverElapsedInterval() public {
        uint256 t0 = 1_000_000;
        vm.warp(t0);
        IdentityBeacon beacon = new IdentityBeacon(new MockIdentityVerifier(), 100);
        beacon.increaseCardinalityCap(10);

        // value 100 holds for one day, then updates to 200
        vm.warp(t0 + 1 days);
        beacon.update("", abi.encode(_singleValue(200)));

        // one more day passes at 200
        vm.warp(t0 + 2 days);

        // window [t0, t0 + 2d]: 100 over day 1, 200 over day 2 => average 150 (the bug would report 200)
        assertEq(beacon.twAvg(2 days), 150);
    }
}

/// @dev Returns the inputs decoded as the verified data array (no signature checking).
contract MockIdentityVerifier is IVerifier {
    function verify(bytes calldata, bytes calldata inputs) external pure returns (uint256[] memory) {
        return abi.decode(inputs, (uint256[]));
    }
}
