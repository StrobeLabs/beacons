// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { WeightedSum } from "src/core/composite/composers/WeightedSum.sol";
import { IBeacon } from "src/interfaces/IBeacon.sol";
import { IComposer } from "src/interfaces/IComposer.sol";
import { WAD } from "src/libraries/Constants.sol";
import { MockBeacon } from "../mocks/MockBeacon.sol";
import { BaseTest } from "../BaseTest.sol";

abstract contract CompositeBeaconFixture is BaseTest {
    address internal keeper = makeAddr("keeper");

    IBeacon[] internal referenceBeacons;
    IComposer internal composer;

    function setUp() public {
        // Each weight is 1e18, so the basket index is the sum of the two indices.
        referenceBeacons.push(new MockBeacon(100));
        referenceBeacons.push(new MockBeacon(250));

        composer = new WeightedSum(toArray(WAD, WAD));
    }
}
