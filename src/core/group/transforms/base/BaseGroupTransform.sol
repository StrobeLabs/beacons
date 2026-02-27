// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import {IGroupTransform} from "../../../../interfaces/IGroupTransform.sol";

/// @title BaseGroupTransform
/// @notice A base group transform that contains common information for group transforms.
abstract contract BaseGroupTransform is IGroupTransform {
    uint256 internal immutable INDEX_SCALE;

    constructor(uint256 _indexScale) {
        INDEX_SCALE = _indexScale;
    }

    /// @inheritdoc IGroupTransform
    function indexScale() external view returns (uint256) {
        return INDEX_SCALE;
    }
}
