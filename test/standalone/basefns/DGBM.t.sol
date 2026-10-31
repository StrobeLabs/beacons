// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { DGBM } from "../../../src/core/standalone/basefns/DGBM.sol";
import { WAD } from "../../../src/libraries/Constants.sol";
import { Test } from "forge-std/Test.sol";

/// @notice L-02: DGBM must reject derived-value configurations that silently produce zero-movement
/// updates (zero decay clears prior counts; dust sigmaBase * scalingFactor rounds SCALED_SIGMA_BASE
/// to zero).
contract DGBMTest is Test {
    function test_Constructor_RevertsOnZeroDecay() public {
        vm.expectRevert(DGBM.InvalidDecay.selector);
        new DGBM(0.1e18, WAD, 0, WAD / 2, address(this));
    }

    function test_Constructor_RevertsOnDustScaledSigmaBase() public {
        // sigmaBase * scalingFactor / WAD = 1 * 1 / 1e18 = 0
        vm.expectRevert(DGBM.InvalidScaledSigmaBase.selector);
        new DGBM(1, 1, WAD / 2, WAD / 2, address(this));
    }

    function test_Constructor_AcceptsValidConfig() public {
        DGBM dgbm = new DGBM(0.1e18, WAD, WAD / 2, WAD / 2, address(this));
        assertGt(dgbm.SCALED_SIGMA_BASE(), 0);
        assertEq(dgbm.DECAY(), WAD / 2);
    }
}
