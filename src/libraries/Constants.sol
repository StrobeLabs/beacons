// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

// 2^96
uint256 constant Q96 = 79_228_162_514_264_337_593_543_950_336;

uint256 constant WAD = 1e18;
int256 constant INT_WAD = 1e18;
uint256 constant HALF_WAD = 0.5e18;
int256 constant INT_HALF_WAD = 0.5e18;

uint256 constant WEI = 1;
uint256 constant WAD_EPSILON = 1e8; // 10^-10 scaled by 1e18
uint256 constant WAD_MINUS_EPSILON = WAD - WAD_EPSILON;

// Lower clamp for inputs to expWad.
int256 constant EXP_UNDERFLOW = -20e18;
// Upper clamp for inputs to expWad.
int256 constant EXP_OVERFLOW = 20e18;
