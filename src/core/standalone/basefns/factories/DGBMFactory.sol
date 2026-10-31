// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { DGBM } from "../DGBM.sol";

/// @title DGBMFactory
/// @notice A factory for creating DGBM base function instances.
contract DGBMFactory {
    /// @notice Creates a new DGBM base function.
    /// @param sigmaBase The base sigma value.
    /// @param scalingFactor The scaling factor.
    /// @param decay The decay parameter.
    /// @param initialPositiveRate The initial positive rate.
    /// @return baseFn The newly created DGBM instance, bindable by the caller.
    /// @dev The caller (msg.sender) becomes the component's binder and must bind it to its parent.
    function createBaseFn(
        uint256 sigmaBase,
        uint256 scalingFactor,
        uint256 decay,
        uint256 initialPositiveRate
    )
        external
        returns (DGBM)
    {
        return new DGBM(sigmaBase, scalingFactor, decay, initialPositiveRate, msg.sender);
    }
}
