// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

/// @title IGroupIndexEngine
/// @notice Interface for engines that compute indices for all classes in a group
/// @dev Operates on vectors; holds shared state internally (like z-values, EMAs)
interface IGroupIndexEngine {
    /// @notice Computes the next indices for all classes given new measurements
    /// @param measurements Array of measurement values per class (WAD scale, sum should equal WAD)
    /// @return nextIndices Array of computed index values per class (WAD scale)
    function nextIndices(uint256[] calldata measurements) external returns (uint256[] memory nextIndices);

    /// @notice Returns the current indices for all classes
    /// @return currentIndices Array of current index values per class (WAD scale)
    function indices() external view returns (uint256[] memory currentIndices);

    /// @notice Returns the number of classes this engine manages
    /// @return count The number of classes
    function classCount() external view returns (uint256 count);
}
