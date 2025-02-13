// SPDX-License-Identifier: GPL-2.0-or-later

pragma solidity >=0.8.0;

/// @notice Computes the next collision resistant key in message/confirmation chain from the previous one.
/// @param seed Original message ID or seed.
/// @return The next message id.
function _genId(uint256 seed) pure returns (uint256) {
    return uint256(keccak256(abi.encode(seed)));
}
