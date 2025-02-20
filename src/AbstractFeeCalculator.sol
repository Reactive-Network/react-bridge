// SPDX-License-Identifier: GPL-2.0-or-later

pragma solidity >=0.8.0;

/// @title Abstract base contract implementing the calculation of bridge fees.
contract AbstractFeeCalculator {
    uint256 constant MAX_FIXED_FEE = 0.1 ether;
    uint256 constant MAX_PERC_FEE = 1000;

    /// @notice Fixed fee (in wei).
    uint256 fixed_fee;

    /// @notice Fee rate in 0.01%s.
    uint256 perc_fee;

    constructor(uint256 _fixed_fee, uint256 _perc_fee) {
        require(_fixed_fee <= MAX_FIXED_FEE, 'Fixed fee set too high');
        require(_perc_fee <= MAX_PERC_FEE, 'Fee rate set too high');
        fixed_fee = _fixed_fee;
        perc_fee = _perc_fee;
    }

    /// @notice Computed the total fee for the given amount to be bridged.
    /// @param amount Amount to be bridged in wei.
    /// @return Total fee to be withheld.
    function _computeFee(uint256 amount) internal view returns (uint256) {
        return fixed_fee + (amount * perc_fee / 10000);
    }
}
