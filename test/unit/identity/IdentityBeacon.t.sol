// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { IdentityBeacon } from "src/core/identity/IdentityBeacon.sol";
import { DecodingVerifier } from "../../mocks/DecodingVerifier.sol";
import { BaseTest } from "../../utils/BaseTest.sol";

contract IdentityBeaconTwapTest is BaseTest {
    function test_Index_TracksLastAcceptedUpdate() public {
        uint256 t0 = START_TIME;
        vm.warp(t0);
        IdentityBeacon beacon = new IdentityBeacon(new DecodingVerifier(), 100);

        (uint256 index, uint256 updatedAt) = beacon.index();
        assertEq(index, 100);
        assertEq(updatedAt, t0);

        vm.warp(t0 + 1 days);
        beacon.update("", abi.encode(toArray(200)));

        (index, updatedAt) = beacon.index();
        assertEq(index, 200);
        assertEq(updatedAt, t0 + 1 days);
    }

    function test_Twap_WeightsPreviousIndexOverElapsedInterval() public {
        uint256 t0 = START_TIME;
        vm.warp(t0);
        IdentityBeacon beacon = new IdentityBeacon(new DecodingVerifier(), 100);
        beacon.increaseCardinalityCap(10);

        vm.warp(t0 + 1 days);
        beacon.update("", abi.encode(toArray(200)));

        vm.warp(t0 + 2 days);

        // The index held at 100 for the first day and 200 for the second.
        assertEq(beacon.twAvg(2 days), 150);
    }
}
