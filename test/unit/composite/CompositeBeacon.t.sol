// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { CompositeBeacon } from "src/core/composite/CompositeBeacon.sol";
import { WeightedSum } from "src/core/composite/composers/WeightedSum.sol";
import { IBeacon } from "src/interfaces/IBeacon.sol";
import { ICompositeBeacon } from "src/interfaces/ICompositeBeacon.sol";
import { WAD } from "src/libraries/Constants.sol";
import { MockBeacon } from "../../mocks/MockBeacon.sol";
import { CompositeBeaconFixture } from "../../utils/CompositeBeaconFixture.sol";

contract CompositeBeaconTest is CompositeBeaconFixture {
    function _newBeacon(address keeper_) internal returns (CompositeBeacon) {
        return new CompositeBeacon(referenceBeacons, composer, keeper_);
    }

    function test_Constructor_RevertsOnZeroKeeper() public {
        vm.expectRevert(ICompositeBeacon.InvalidKeeper.selector);
        _newBeacon(address(0));
    }

    function test_Keeper_ReturnsConfiguredKeeper() public {
        CompositeBeacon beacon = _newBeacon(keeper);
        assertEq(beacon.keeper(), keeper);
    }

    function test_Index_StillComposesReferenceBeacons() public {
        CompositeBeacon beacon = _newBeacon(keeper);
        (uint256 index, uint256 updatedAt) = beacon.index();
        assertEq(index, 350);
        assertEq(updatedAt, block.timestamp);
    }

    function test_Index_UsesOldestConstituentUpdate() public {
        uint256 t0 = START_TIME;
        vm.warp(t0);
        MockBeacon a = new MockBeacon(100);
        MockBeacon b = new MockBeacon(250);
        IBeacon[] memory refs = new IBeacon[](2);
        refs[0] = a;
        refs[1] = b;
        CompositeBeacon beacon = new CompositeBeacon(refs, composer, keeper);

        (uint256 index, uint256 updatedAt) = beacon.index();
        assertEq(index, 350);
        assertEq(updatedAt, t0);

        uint256 t1 = t0 + 1 hours;
        vm.warp(t1);
        a.setIndex(150);

        (index, updatedAt) = beacon.index();
        assertEq(index, 400);
        assertEq(updatedAt, t0); // b last updated at t0.

        uint256 t2 = t0 + 2 hours;
        vm.warp(t2);
        b.setIndex(250); // a now has the oldest timestamp, t1.

        (index, updatedAt) = beacon.index();
        assertEq(index, 400);
        assertEq(updatedAt, t1);
    }

    function test_Index_ThreeLegs_StaleLegAgesTheBasket() public {
        uint256 t0 = START_TIME;
        vm.warp(t0);
        MockBeacon a = new MockBeacon(100);
        MockBeacon b = new MockBeacon(100);
        MockBeacon c = new MockBeacon(100);
        IBeacon[] memory refs = new IBeacon[](3);
        refs[0] = a;
        refs[1] = b;
        refs[2] = c;

        WeightedSum threeWay = new WeightedSum(toArray(WAD, WAD, WAD));
        CompositeBeacon beacon = new CompositeBeacon(refs, threeWay, keeper);

        uint256 t1 = t0 + 1 hours;
        vm.warp(t1);
        a.setIndex(200);
        b.setIndex(200);

        (uint256 index, uint256 updatedAt) = beacon.index();
        assertEq(index, 500); // 200 + 200 + 100
        assertEq(updatedAt, t0); // c last updated at t0.
    }

    function test_Update_RevertsWhenCallerIsNotKeeper() public {
        CompositeBeacon beacon = _newBeacon(keeper);

        vm.prank(attacker);
        vm.expectRevert(ICompositeBeacon.UnauthorizedUpdate.selector);
        beacon.update();
    }

    function test_Update_SucceedsForKeeper() public {
        CompositeBeacon beacon = _newBeacon(keeper);

        vm.expectEmit(true, true, true, true, address(beacon));
        emit IBeacon.IndexUpdated(350);

        vm.prank(keeper);
        beacon.update();
    }

    function test_Update_NonKeeperCannotCompressTwapWindow() public {
        CompositeBeacon beacon = _newBeacon(keeper);
        beacon.increaseCardinalityCap(10);

        // Twenty accepted writes would overwrite the ten-slot observation buffer.
        for (uint256 i = 0; i < 20; i++) {
            vm.warp(block.timestamp + 12);
            vm.prank(attacker);
            vm.expectRevert(ICompositeBeacon.UnauthorizedUpdate.selector);
            beacon.update();
        }
    }

    /// @dev Both hours use the keeper's sample of 350, even if a constituent changes before the average is read.
    function test_TwAvg_ExtrapolatesFromKeeperSampleNotLiveSpike() public {
        MockBeacon a = new MockBeacon(100);
        MockBeacon b = new MockBeacon(250);
        IBeacon[] memory refs = new IBeacon[](2);
        refs[0] = a;
        refs[1] = b;

        CompositeBeacon beacon = new CompositeBeacon(refs, composer, keeper);
        beacon.increaseCardinalityCap(10); // retain the t0 observation across the keeper update

        // The keeper samples the basket one hour after deployment.
        uint256 t0 = block.timestamp;
        vm.warp(t0 + 1 hours);
        vm.prank(keeper);
        beacon.update();

        // Change a constituent at the end of the second hour without taking a keeper sample.
        vm.warp(t0 + 2 hours);
        a.setIndex(100_000); // The live basket now reads 100,250.

        // Using the live price for the second hour would give an average of 50,300.
        assertEq(beacon.twAvg(2 hours), 350, "twAvg must not backfill the interval with a live constituent spike");
    }
}
