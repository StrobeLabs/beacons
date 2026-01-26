// SPDX-License-Identifier: MIT
pragma solidity 0.8.30;

import {CGBM} from "./CGBM.sol";

/// @title CGBMFactory
/// @notice A factory for creating CGBM index engines.
contract CGBMFactory {
    /// @notice Creates a new CGBM index engine.
    /// @param sigmaBase The base volatility. Scaled by 1e18.
    /// @param quadraticPowerLaw Whether to use a quadratic or linear power law.
    /// @param floor The minimum magnitude floor. Scaled by 1e18.
    /// @param decay The EMA decay factor. Scaled by 1e18 (cumulative when set to 1).
    /// @param scalingFactor The scaling factor for log returns. Scaled by 1e18.
    /// @return cgbm The newly created CGBM index engine.
    function createIndexEngine(
        uint256 sigmaBase,
        bool quadraticPowerLaw,
        uint256 floor,
        uint256 decay,
        uint256 scalingFactor
    ) external returns (CGBM) {
        return new CGBM(sigmaBase, quadraticPowerLaw, floor, decay, scalingFactor);
    }
}
