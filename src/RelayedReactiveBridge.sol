// SPDX-License-Identifier: GPL-2.0-or-later

pragma solidity >=0.8.0;

import './ReactiveBridge.sol';
import './callback-relay/CallbackRelay.sol';

contract RelayedReactiveBridge is ReactiveBridge {
    CallbackRelay public immutable callback_relay;

    constructor(
        uint256 _reactive_chain_id,
        uint256 _chain_id,
        address _bridge_addr,
        uint8 _confirmations,
        bool _allow_cancellations,
        uint256 _cancellation_threshold,
        uint256 _fixed_fee,
        uint256 _perc_fee,
        bool _allow_bridging,
        CallbackRelay _callback_relay
    ) ReactiveBridge(
        _reactive_chain_id,
        _chain_id,
        _bridge_addr,
        _confirmations,
        _allow_cancellations,
        _cancellation_threshold,
        _fixed_fee,
        _perc_fee,
        _allow_bridging
    ) payable {
        callback_relay = _callback_relay;
    }

    function _transportCallback(
        uint256 _chain_id,
        address recipient,
        uint64 gas_limit,
        bytes memory payload
    ) override internal {
        callback_relay.requestCallback(_chain_id, recipient, gas_limit, payload);
    }
}
