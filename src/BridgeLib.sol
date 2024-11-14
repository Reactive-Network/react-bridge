// SPDX-License-Identifier: GPL-2.0-or-later

pragma solidity >=0.8.0;

function _genId(uint256 seed) view returns (uint256) {
    // This relies on certain security assumptions about the transport.
    return uint256(keccak256(abi.encode(seed, block.number, gasleft())));
}

function _computeFee(uint256 amount) pure returns (uint256) {
    return 100 + (amount / 10);
}
