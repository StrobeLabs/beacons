// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { Test } from "forge-std/Test.sol";
import { FixedPointMathLib } from "solady/src/utils/FixedPointMathLib.sol";
import { RelativeDominance } from "src/core/group/groupfns/RelativeDominance.sol";
import { WAD } from "src/libraries/Constants.sol";

contract RelativeDominanceFuzzTest is Test {
    using FixedPointMathLib for uint256;

    /// @dev Start both accumulators at steady state for the sampled means and decay rates. The 1e9 z-space
    /// tolerance allows for rounding when computing the initial state and normalizing it.
    function testFuzz_StationaryDistribution_ProducesEqualIndices(
        uint256 muA,
        uint256 muB,
        uint256 decayFast,
        uint256 decaySlow,
        uint256 alpha
    )
        public
    {
        muA = bound(muA, 0.01e18, 1e18);
        muB = bound(muB, 0.01e18, 1e18);
        decayFast = bound(decayFast, 0.5e18, 0.95e18);
        decaySlow = bound(decaySlow, decayFast + 0.01e18, 0.999e18);
        alpha = bound(alpha, 0.001e18, 1e18);

        uint256[] memory initFast = new uint256[](2);
        initFast[0] = muA.divWad(WAD - decayFast);
        initFast[1] = muB.divWad(WAD - decayFast);
        uint256[] memory initSlow = new uint256[](2);
        initSlow[0] = muA.divWad(WAD - decaySlow);
        initSlow[1] = muB.divWad(WAD - decaySlow);

        RelativeDominance rd = new RelativeDominance(3, alpha, decayFast, decaySlow, initFast, initSlow, address(this));
        rd.bind(address(this));

        uint256[] memory p = new uint256[](3);
        (p[0], p[1], p[2]) = (0, muA, muB);

        int256[] memory z = rd.zSpaceIndices(new int256[](2), p);
        assertApproxEqAbs(z[0], z[1], 1e9, "stationary distribution must produce equal relative indices");
    }
}
