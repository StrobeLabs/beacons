// SPDX-License-Identifier: MIT
pragma solidity 0.8.30;

import {CGBM} from "./CGBM.sol";

/// @title CGBMFactory
/// @notice A factory for creating CGBM index engines.
contract CGBMFactory {
    /// @notice Creates a new CGBM index engine.
    /// @param sigmaBase The base volatility. Scaled by 1e18.
    /// @param alpha The power law exponent. Scaled by 1e18.
    /// @param initialSigmaRatio The initial sigma ratio (M_down/M_up). Scaled by 1e18.
    /// @param varianceScaling Whether to apply variance scaling to normalize total volatility.
    /// @param decay The EMA decay factor. Scaled by 1e18 (cumulative when set to 1).
    /// @param scalingFactor The scaling factor for log returns. Scaled by 1e18.
    /// @return cgbm The newly created CGBM index engine.
    function createIndexEngine(
        uint256 sigmaBase,
        uint256 alpha,
        uint256 initialSigmaRatio,
        bool varianceScaling,
        uint256 decay,
        uint256 scalingFactor
    ) external returns (CGBM) {
        return new CGBM(sigmaBase, alpha, initialSigmaRatio, varianceScaling, decay, scalingFactor);
    }
}
