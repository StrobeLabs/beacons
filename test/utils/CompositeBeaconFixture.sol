// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { Test } from "forge-std/Test.sol";
import { WeightedSum } from "src/core/composite/composers/WeightedSum.sol";
import { IBeacon } from "src/interfaces/IBeacon.sol";
import { IComposer } from "src/interfaces/IComposer.sol";
import { WAD } from "src/libraries/Constants.sol";

abstract contract CompositeBeaconFixture is Test {
    address internal keeper = makeAddr("keeper");
    address internal attacker = makeAddr("attacker");

    IBeacon[] internal referenceBeacons;
    IComposer internal composer;

    function setUp() public {
        // Each weight is 1e18, so the basket index is the sum of the two indices.
        referenceBeacons.push(new MockBeacon(100));
        referenceBeacons.push(new MockBeacon(250));

        uint256[] memory weights = new uint256[](2);
        weights[0] = WAD;
        weights[1] = WAD;
        composer = new WeightedSum(weights);
    }
}

/// @dev Returns a fixed index and deployment timestamp.
contract MockBeacon is IBeacon {
    uint256 private immutable _INDEX;
    uint256 private immutable _UPDATED_AT;

    constructor(uint256 index_) {
        _INDEX = index_;
        _UPDATED_AT = block.timestamp;
    }

    function index() external view override returns (uint256, uint256) {
        return (_INDEX, _UPDATED_AT);
    }

    function twAvg(uint32) external view override returns (uint256) {
        return _INDEX;
    }

    function increaseCardinalityCap(uint16) external pure override { }
}
