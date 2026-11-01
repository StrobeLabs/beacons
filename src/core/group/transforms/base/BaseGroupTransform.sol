// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { IGroupTransform } from "../../../../interfaces/IGroupTransform.sol";

/// @title BaseGroupTransform
/// @notice Stores the scale used to publish group indices.
abstract contract BaseGroupTransform is IGroupTransform {
    /// @dev The configured scale of published group indices.
    uint256 internal immutable _INDEX_SCALE;

    /*//////////////////////////////////////////////////////////////////////////
                                   CONSTRUCTOR
    //////////////////////////////////////////////////////////////////////////*/

    /// @notice Sets the published index scale.
    /// @param indexScale_ The scale of published group indices.
    constructor(uint256 indexScale_) {
        _INDEX_SCALE = indexScale_;
    }

    /*//////////////////////////////////////////////////////////////////////////
                               COMPONENT INTERFACE
    //////////////////////////////////////////////////////////////////////////*/

    /// @inheritdoc IGroupTransform
    function indexScale() external view override returns (uint256) {
        return _INDEX_SCALE;
    }
}
