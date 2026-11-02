// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { IBeacon } from "src/interfaces/IBeacon.sol";

/// @dev Reports the index and the time it was last set. After arm(), index() and twAvg() revert.
contract MockBeacon is IBeacon {
    uint256 private _index;
    uint256 private _updatedAt;
    bool private _reverts;

    constructor(uint256 index_) {
        setIndex(index_);
    }

    function setIndex(uint256 index_) public {
        _index = index_;
        _updatedAt = block.timestamp;
    }

    function arm() external {
        _reverts = true;
    }

    function index() external view override returns (uint256, uint256) {
        require(!_reverts, "index reverts");
        return (_index, _updatedAt);
    }

    function twAvg(uint32) external view override returns (uint256) {
        require(!_reverts, "twAvg reverts");
        return _index;
    }

    function increaseCardinalityCap(uint16) external pure override { }
}
