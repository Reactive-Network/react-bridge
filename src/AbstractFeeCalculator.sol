// SPDX-License-Identifier: GPL-2.0-or-later

pragma solidity >=0.8.0;

contract AbstractFeeCalculator {
    uint256 fixed_fee;
    uint256 perc_fee;

    constructor(uint256 _fixed_fee, uint256 _perc_fee) {
        fixed_fee = _fixed_fee;
        perc_fee = _perc_fee;
    }

    function _computeFee(uint256 amount) internal view returns (uint256) {
        return fixed_fee + (amount * perc_fee / 10000);
    }
}
