// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import {SimplexDGBM} from "../../src/group-index-engines/SimplexDGBM/SimplexDGBM.sol";
import {SimplexDGBMFactory} from "../../src/group-index-engines/SimplexDGBM/SimplexDGBMFactory.sol";
import {Test} from "forge-std/Test.sol";

contract SimplexDGBMTest is Test {
    uint256 constant WAD = 1e18;

    SimplexDGBM public engine;
    SimplexDGBMFactory public factory;

    function setUp() public {
        factory = new SimplexDGBMFactory();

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

    function test_nextIndices_winnerGetsBoost() public {
        // Class 0 wins
        uint256[] memory measurements = new uint256[](3);
        measurements[0] = 0.6e18;
        measurements[1] = 0.2e18;
        measurements[2] = 0.2e18;

        uint256[] memory indicesBefore = engine.indices();
        uint256[] memory indicesAfter = engine.nextIndices(measurements);

        // Class 0 should have higher index after winning
        assertGt(indicesAfter[0], indicesBefore[0]);

        // Sum should still equal WAD
        uint256 sum = indicesAfter[0] + indicesAfter[1] + indicesAfter[2];
        assertEq(sum, WAD);
    }

    function test_nextIndices_multipleUpdates_convergence() public {
        // Repeatedly have class 0 win
        uint256[] memory measurements = new uint256[](3);
        measurements[0] = 0.8e18;
        measurements[1] = 0.1e18;
        measurements[2] = 0.1e18;

        for (uint256 i = 0; i < 10; i++) {
            engine.nextIndices(measurements);
        }

        uint256[] memory indices = engine.indices();

        // Class 0 should dominate after multiple wins
        assertGt(indices[0], 0.5e18);

        // Sum should still equal WAD
        uint256 sum = indices[0] + indices[1] + indices[2];
        assertEq(sum, WAD);
    }

    function test_nextIndices_irrelevantClassIgnored() public {
        // Create engine with class 2 as irrelevant
        uint256[] memory classProbs = new uint256[](3);
        classProbs[0] = 0.4e18;
        classProbs[1] = 0.4e18;
        classProbs[2] = 0.2e18;

        SimplexDGBM engineWithIrrelevant = factory.createIndexEngine(3, 0.1e18, 1e18, 1e18, classProbs, 2); // class 2 is irrelevant

        uint256[] memory indicesBefore = engineWithIrrelevant.indices();

        // Class 2 (irrelevant) wins
        uint256[] memory measurements = new uint256[](3);
        measurements[0] = 0.2e18;
        measurements[1] = 0.2e18;
        measurements[2] = 0.6e18;

        uint256[] memory indicesAfter = engineWithIrrelevant.nextIndices(measurements);

        // Indices should not change when irrelevant class wins
        assertEq(indicesAfter[0], indicesBefore[0]);
        assertEq(indicesAfter[1], indicesBefore[1]);
        assertEq(indicesAfter[2], indicesBefore[2]);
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

        vm.expectRevert(SimplexDGBM.InvalidMeasurementsLength.selector);
        engine.nextIndices(measurements);
    }

    function test_revert_invalidClassCount() public {
        uint256[] memory classProbs = new uint256[](0);

        vm.expectRevert(SimplexDGBM.InvalidClassCount.selector);
        factory.createIndexEngine(0, 0.1e18, 1e18, 1e18, classProbs, type(uint256).max);
    }

    function test_revert_invalidClassProbsSum() public {
        uint256[] memory classProbs = new uint256[](2);
        classProbs[0] = 0.3e18;
        classProbs[1] = 0.3e18; // Sum != WAD

        vm.expectRevert(SimplexDGBM.InvalidClassProbsSum.selector);
        factory.createIndexEngine(2, 0.1e18, 1e18, 1e18, classProbs, type(uint256).max);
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
