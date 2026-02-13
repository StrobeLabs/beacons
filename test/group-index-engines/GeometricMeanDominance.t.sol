// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import {GeometricMeanDominance} from "../../src/group-index-engines/GeometricMeanDominance/GeometricMeanDominance.sol";
import {
    GeometricMeanDominanceFactory
} from "../../src/group-index-engines/GeometricMeanDominance/GeometricMeanDominanceFactory.sol";
import {FixedPointMathLib} from "@solady/src/utils/FixedPointMathLib.sol";
import {Test} from "forge-std/Test.sol";

contract GeometricMeanDominanceTest is Test {
    using FixedPointMathLib for uint256;

    uint256 constant WAD = 1e18;

    GeometricMeanDominance public engine;
    GeometricMeanDominanceFactory public factory;

    function setUp() public {
        factory = new GeometricMeanDominanceFactory();

        engine = factory.createIndexEngine(
            3, // classCount
            0.9e18, // decayFast
            0.99e18, // decaySlow
            0.1e18, // alpha
            type(uint256).max // no outside class
        );
    }

    function test_initialIndices() public view {
        uint256[] memory indices = engine.indices();
        assertEq(indices.length, 3);

        // All indices should be positive
        assertGt(indices[0], 0);
        assertGt(indices[1], 0);
        assertGt(indices[2], 0);
    }

    function test_nextIndices_dominantClassIncreases() public {
        // Class 0 dominates
        uint256[] memory measurements = new uint256[](3);
        measurements[0] = 0.7e18;
        measurements[1] = 0.15e18;
        measurements[2] = 0.15e18;

        uint256[] memory indicesBefore = engine.indices();
        uint256[] memory indicesAfter = engine.nextIndices(measurements);

        // Class 0 should increase relative to others
        uint256 ratio0Before = indicesBefore[0].divWad(indicesBefore[1] + indicesBefore[2]);
        uint256 ratio0After = indicesAfter[0].divWad(indicesAfter[1] + indicesAfter[2]);
        assertGt(ratio0After, ratio0Before);
    }

    function test_nextIndices_multipleUpdates() public {
        // Consistently favor class 0
        uint256[] memory measurements = new uint256[](3);
        measurements[0] = 0.6e18;
        measurements[1] = 0.2e18;
        measurements[2] = 0.2e18;

        for (uint256 i = 0; i < 10; i++) {
            engine.nextIndices(measurements);
        }

        uint256[] memory indices = engine.indices();

        // Class 0 should dominate
        assertGt(indices[0], indices[1]);
        assertGt(indices[0], indices[2]);
    }

    function test_productInvariant() public {
        // The geometric mean invariant is that product(indices) should be approximately constant
        // More specifically, log-centered values sum to 0, so product = 1 (in WAD terms, WAD^n / WAD^(n-1))

        uint256[] memory measurements = new uint256[](3);
        measurements[0] = 0.5e18;
        measurements[1] = 0.3e18;
        measurements[2] = 0.2e18;

        engine.nextIndices(measurements);

        uint256[] memory indices = engine.indices();

        // Compute geometric mean (product^(1/n))
        // For product = 1 invariant, geometric mean should be close to WAD
        uint256 product = indices[0].mulWad(indices[1]).mulWad(indices[2]);

        // The product should be approximately WAD (allowing for numerical precision)
        // Note: Due to fixed-point math limitations, we use a tolerance
        assertApproxEqRel(product, WAD, 0.1e18); // 10% tolerance for numerical stability
    }

    function test_classCount() public view {
        assertEq(engine.classCount(), 3);
    }

    function test_mFast() public view {
        uint256[] memory mFastValues = engine.mFast();
        assertEq(mFastValues.length, 3);
    }

    function test_mSlow() public view {
        uint256[] memory mSlowValues = engine.mSlow();
        assertEq(mSlowValues.length, 3);
    }

    function test_revert_invalidMeasurementsLength() public {
        uint256[] memory measurements = new uint256[](2);
        measurements[0] = 0.5e18;
        measurements[1] = 0.5e18;

        vm.expectRevert(GeometricMeanDominance.InvalidMeasurementsLength.selector);
        engine.nextIndices(measurements);
    }

    function test_revert_invalidClassCount() public {
        vm.expectRevert(GeometricMeanDominance.InvalidClassCount.selector);
        factory.createIndexEngine(0, 0.9e18, 0.99e18, 0.1e18, type(uint256).max);
    }

    function test_revert_invalidDecayFast() public {
        vm.expectRevert(GeometricMeanDominance.InvalidDecayFast.selector);
        factory.createIndexEngine(3, 1.1e18, 0.99e18, 0.1e18, type(uint256).max);
    }

    function test_revert_invalidDecaySlow() public {
        vm.expectRevert(GeometricMeanDominance.InvalidDecaySlow.selector);
        factory.createIndexEngine(3, 0.9e18, 1.1e18, 0.1e18, type(uint256).max);
    }

    function test_revert_invalidAlpha() public {
        vm.expectRevert(GeometricMeanDominance.InvalidAlpha.selector);
        factory.createIndexEngine(3, 0.9e18, 0.99e18, 0, type(uint256).max);
    }

    function testFuzz_positiveIndices(uint256[3] memory rawMeasurements) public {
        // Normalize measurements to sum to WAD
        uint256 total = 0;
        for (uint256 i = 0; i < 3; i++) {
            rawMeasurements[i] = bound(rawMeasurements[i], 1, type(uint128).max);
            total += rawMeasurements[i];
        }

        uint256[] memory measurements = new uint256[](3);
        uint256 remaining = WAD;
        for (uint256 i = 0; i < 2; i++) {
            measurements[i] = (rawMeasurements[i] * WAD) / total;
            remaining -= measurements[i];
        }
        measurements[2] = remaining;

        engine.nextIndices(measurements);

        uint256[] memory indices = engine.indices();

        // All indices should remain positive
        assertGt(indices[0], 0);
        assertGt(indices[1], 0);
        assertGt(indices[2], 0);
    }
}
