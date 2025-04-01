// SPDX-License-Identifier: GPL-2.0-or-later

pragma solidity >=0.8.0;

import '../Bridge.sol';

contract Faucet is Bridge {
    uint8 private constant REQUIRED_CONFIRMATIONS = 1;

    uint256 public epoch_duration;
    uint256 public epoch_limit;
    uint256 public addr_limit;

    uint256 public cur_epoch;
    uint256 public epoch_use;

    mapping(address => uint256) public last_use_epoch;
    mapping(address => uint256) public usage;

    constructor(
        address _callback_proxy,
        IERC20ForciblyMintableBurnable _tether,
        uint256 _gas_fee,
        uint256 _epoch_duration,
        uint256 _epoch_limit,
        uint256 _addr_limit
    ) Bridge(
        _callback_proxy,
        REQUIRED_CONFIRMATIONS,
        false,
        1_000_000,
        _tether,
        false,
        false,
        0,
        0,
        _gas_fee
    ) payable {
        epoch_duration = _epoch_duration;
        epoch_limit = _epoch_limit;
        addr_limit = _addr_limit;
        calcEpoch();
    }

    function setEpochLimit(uint256 _epoch_limit) external onlyOwner {
        epoch_limit = _epoch_limit;
    }

    function setAddrLimit(uint256 _addr_limit) external onlyOwner {
        addr_limit = _addr_limit;
    }

    function calcEpoch() internal {
        uint256 epoch = block.number / epoch_duration;
        if (epoch != cur_epoch) {
            epoch_use = 0;
            cur_epoch = epoch;
        }
    }

    function validateMsg(
        address /* sender */,
        address recipient,
        uint256 amount
    ) override internal {
        calcEpoch();
        if (last_use_epoch[recipient] != cur_epoch) {
            last_use_epoch[recipient] = cur_epoch;
            usage[recipient] = 0;
        }
        usage[recipient] += amount;
        require(usage[recipient] <= addr_limit, 'Address amount exceeded');
        epoch_use += amount;
        require(epoch_use <= epoch_limit, 'Epoch limit exceeded');
    }
}
