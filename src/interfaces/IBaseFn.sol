// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

/// @title IBaseFn
/// @notice Converts a prediction into a change in the z-space index.
interface IBaseFn {
    /// @notice The prediction is outside the base function's domain.
    error InvalidPrediction();

    /// @notice Calculates the z-space index delta from a prediction.
    /// @param prediction The WAD-scaled prediction.
    /// @return zDelta The z-space index delta.
    function zDelta(uint256 prediction) external returns (int256);

    /// @notice Returns the price-neutral (Itô) correction for the last call to zDelta.
    /// @dev With Unbounded, the beacon subtracts c_t from dz before clamping. DGBM computes the binary
    /// log moment ln E[exp(dz) | F_{t-1}] from the pre-observation state. CGBM uses a second-order approximation
    /// and returns zero on a no-signal step. Base functions with no scalar price drift may return zero.
    /// @return correction The signed, WAD-scaled correction c_t.
    function driftCorrection() external view returns (int256);
}
