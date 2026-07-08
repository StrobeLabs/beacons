// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

/// @title IBaseFn
/// @notice Interface for base functions that convert predictions into z-space index deltas.
interface IBaseFn {
    /// @notice Thrown when an unexpected prediction is received.
    error InvalidPrediction();

    /// @notice Calculates the z-space index delta from a prediction.
    /// @param prediction The prediction. Scaled by WAD.
    /// @return zDelta The z-space index delta.
    function zDelta(uint256 prediction) external returns (int256);

    /// @notice The per-update price-neutral (Itô) correction c_t for the most recent zDelta.
    /// @dev F_{t-1}-measurable, computed from the pre-observation snapshot in zDelta. A drift-correcting
    ///      transform (Unbounded) has the beacon subtract it so E[exp(dz - c_t) | F] = 1; 0 on a no-signal
    ///      step. Base functions with no scalar price-space drift may return 0.
    /// @return correction The correction c_t. Scaled by WAD (signed).
    function driftCorrection() external view returns (int256);
}
