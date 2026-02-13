// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import {SimplexCGBM} from "../../src/group-index-engines/SimplexCGBM/SimplexCGBM.sol";
import {SimplexCGBMFactory} from "../../src/group-index-engines/SimplexCGBM/SimplexCGBMFactory.sol";
import {Test} from "forge-std/Test.sol";

contract SimplexCGBMTest is Test {
    uint256 constant WAD = 1e18;

    SimplexCGBM public engine;
    SimplexCGBMFactory public factory;

    function setUp() public {
        factory = new SimplexCGBMFactory();

        // Create engine with 3 classes, uniform priors
        uint256[] memory classProbs = new uint256[](3);
        classProbs[0] = WAD / 3;
        classProbs[1] = WAD / 3;
        classProbs[2] = WAD - (WAD / 3) - (WAD / 3); // Ensure sum = WAD

        engine = factory.createIndexEngine(
            3, // classCount
            0.1e18, // sigmaBase
            1e18, // scaleFactor
            1e18, // steepness
            classProbs,
            type(uint256).max // no irrelevant class
        );
    }

    function test_initialIndices_areUniform() public view {
        uint256[] memory indices = engine.indices();
        assertEq(indices.length, 3);

        // With uniform priors and z=0, softmax should give uniform distribution
        uint256 sum = indices[0] + indices[1] + indices[2];
        assertEq(sum, WAD);

        // Each should be approximately 1/3
        assertApproxEqRel(indices[0], WAD / 3, 0.01e18);
        assertApproxEqRel(indices[1], WAD / 3, 0.01e18);
        assertApproxEqRel(indices[2], WAD / 3, 0.01e18);
    }

    function test_nextIndices_continuousUpdate() public {
        // Class 0 has higher probability than baseline
        uint256[] memory measurements = new uint256[](3);
        measurements[0] = 0.5e18; // Higher than 1/3 baseline
        measurements[1] = 0.25e18; // Lower than 1/3 baseline
        measurements[2] = 0.25e18; // Lower than 1/3 baseline

        uint256[] memory indicesBefore = engine.indices();
        uint256[] memory indicesAfter = engine.nextIndices(measurements);

        // Class 0 should increase (prediction > baseline)
        assertGt(indicesAfter[0], indicesBefore[0]);

        // Class 1 and 2 should decrease (prediction < baseline)
        assertLt(indicesAfter[1], indicesBefore[1]);
        assertLt(indicesAfter[2], indicesBefore[2]);

        // Sum should still equal WAD
        uint256 sum = indicesAfter[0] + indicesAfter[1] + indicesAfter[2];
        assertEq(sum, WAD);
    }

    function test_nextIndices_noChangeWhenMatchingBaseline() public {
        // Measurements match baseline exactly
        uint256[] memory classProbs = engine.classProbs();
        uint256[] memory measurements = new uint256[](3);
        measurements[0] = classProbs[0];
        measurements[1] = classProbs[1];
        measurements[2] = classProbs[2];

        uint256[] memory indicesBefore = engine.indices();
        uint256[] memory indicesAfter = engine.nextIndices(measurements);

        // Indices should remain approximately the same
        assertApproxEqRel(indicesAfter[0], indicesBefore[0], 0.001e18);
        assertApproxEqRel(indicesAfter[1], indicesBefore[1], 0.001e18);
        assertApproxEqRel(indicesAfter[2], indicesBefore[2], 0.001e18);
    }

    function test_nextIndices_multipleUpdates_convergence() public {
        // Consistently higher probability for class 0
        uint256[] memory measurements = new uint256[](3);
        measurements[0] = 0.6e18;
        measurements[1] = 0.2e18;
        measurements[2] = 0.2e18;

        for (uint256 i = 0; i < 20; i++) {
            engine.nextIndices(measurements);
        }

        uint256[] memory indices = engine.indices();

        // Class 0 should dominate after consistent updates
        assertGt(indices[0], 0.5e18);

        // Sum should still equal WAD
        uint256 sum = indices[0] + indices[1] + indices[2];
        assertEq(sum, WAD);
    }

    function test_classCount() public view {
        assertEq(engine.classCount(), 3);
    }

    function test_classProbs() public view {
        uint256[] memory probs = engine.classProbs();
        assertEq(probs.length, 3);
        assertEq(probs[0] + probs[1] + probs[2], WAD);
    }

    function test_revert_invalidMeasurementsLength() public {
        uint256[] memory measurements = new uint256[](2);
        measurements[0] = 0.5e18;
        measurements[1] = 0.5e18;

        vm.expectRevert(SimplexCGBM.InvalidMeasurementsLength.selector);
        engine.nextIndices(measurements);
    }

    function testFuzz_sumInvariant(uint256[3] memory rawMeasurements) public {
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
        uint256 sum = indices[0] + indices[1] + indices[2];

        // Simplex invariant: sum(indices) == WAD
        assertEq(sum, WAD);
    }
}
