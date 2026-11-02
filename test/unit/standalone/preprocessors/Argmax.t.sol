// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

import { Test } from "forge-std/Test.sol";

import { Argmax } from "src/core/standalone/preprocessors/Argmax.sol";
import { IPreprocessor } from "src/interfaces/IPreprocessor.sol";

contract ArgmaxTest is Test {
    function test_InvalidMeasurementScale_Zero() public {
        vm.expectRevert(IPreprocessor.InvalidMeasurementScale.selector);
        new Argmax(0);
    }
}
