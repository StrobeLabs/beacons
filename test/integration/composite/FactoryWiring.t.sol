// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { CompositeBeacon } from "src/core/composite/CompositeBeacon.sol";
import { CompositeBeaconFactory } from "src/core/composite/CompositeBeaconFactory.sol";
import { WeightedSumCompositeFactory } from "src/core/factories/WeightedSumCompositeFactory.sol";
import { ICompositeBeacon } from "src/interfaces/ICompositeBeacon.sol";
import { WAD } from "src/libraries/Constants.sol";
import { CompositeBeaconFixture } from "../../utils/CompositeBeaconFixture.sol";

contract FactoryWiringIntegrationTest is CompositeBeaconFixture {
    function test_Factory_WiresKeeper() public {
        CompositeBeaconFactory factory = new CompositeBeaconFactory();
        CompositeBeacon beacon = factory.createBeacon(referenceBeacons, composer, keeper);

        assertEq(beacon.keeper(), keeper);

        vm.prank(attacker);
        vm.expectRevert(ICompositeBeacon.UnauthorizedUpdate.selector);
        beacon.update();
    }

    function test_WeightedSumFactory_WiresKeeper() public {
        WeightedSumCompositeFactory factory = new WeightedSumCompositeFactory();

        uint256[] memory weights = new uint256[](2);
        weights[0] = WAD;
        weights[1] = WAD;
        CompositeBeacon beacon = factory.createBeacon(referenceBeacons, weights, keeper);

        assertEq(beacon.keeper(), keeper);

        vm.prank(attacker);
        vm.expectRevert(ICompositeBeacon.UnauthorizedUpdate.selector);
        beacon.update();
    }
}
