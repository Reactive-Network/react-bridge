// SPDX-License-Identifier: GPL-2.0-or-later

pragma solidity >=0.8.0;

import '../../lib/reactive-lib/src/abstract-base/AbstractReactive.sol';
import '../../lib/reactive-lib/src/abstract-base/AbstractCallback.sol';

contract CallbackRelay is AbstractReactive, AbstractCallback {
    struct PendingCallback {
        uint256 target_block;
        uint256 chain_id;
        address recipient;
        uint64 gas_limit;
        bytes payload;
    }

    uint64 public constant GAS_LIMIT = 1000000;

    uint256 public immutable cron_topic_0;
    uint256 public immutable min_delay_blocks;
    uint256 public immutable reserve_gas;

    bool public active;
    uint256 public qptr;
    PendingCallback[] public queue;

    constructor(
        uint256 _cron_topic_0,
        uint256 _min_delay_blocks,
        uint256 _reserve_gas
    ) AbstractCallback(address(SERVICE_ADDR)) payable {
        cron_topic_0 = _cron_topic_0;
        min_delay_blocks = _min_delay_blocks;
        reserve_gas = _reserve_gas;
    }

    function react(LogRecord calldata log) virtual external vmOnly {
        _processPendingCallbackQueue(log);
    }

    function subscribe(address rvm_id) external authorizedSenderOnly rvmIdOnly(rvm_id) {
        service.subscribe(
            block.chainid,
            address(service),
            cron_topic_0,
            REACTIVE_IGNORE,
            REACTIVE_IGNORE,
            REACTIVE_IGNORE
        );
    }

    function unsubscribe(address rvm_id) external authorizedSenderOnly rvmIdOnly(rvm_id) {
        service.unsubscribe(
            block.chainid,
            address(service),
            cron_topic_0,
            REACTIVE_IGNORE,
            REACTIVE_IGNORE,
            REACTIVE_IGNORE
        );
    }

    function requestCallback(
        uint256 chain_id,
        address recipient,
        uint64 gas_limit,
        bytes memory payload
    ) external vmOnly {
        _requestCallback(chain_id, recipient, gas_limit, payload);
    }

    function _requestCallback(
        uint256 chain_id,
        address recipient,
        uint64 gas_limit,
        bytes memory payload
    ) internal {
        queue.push(PendingCallback({
            target_block: block.number + min_delay_blocks,
            chain_id: chain_id,
            recipient: recipient,
            gas_limit: gas_limit,
            payload: payload
        }));
        _updateSubscription();
    }

// TODO: remove debug info
event Dbg(uint256 indexed a, uint256 indexed b, bool indexed c);
    function _processPendingCallbackQueue(LogRecord calldata log) internal {
        while (gasleft() > reserve_gas && qptr < queue.length && log.block_number >= queue[qptr].target_block) {
            emit Callback(
                queue[qptr].chain_id,
                queue[qptr].recipient,
                queue[qptr].gas_limit,
                queue[qptr].payload
            );
            ++qptr;
        }
        emit Dbg(gasleft(), reserve_gas, gasleft() > reserve_gas);
        emit Dbg(qptr, queue.length, qptr < queue.length);
        emit Dbg(log.block_number, queue[qptr].target_block, log.block_number >= queue[qptr].target_block);
        _updateSubscription();
    }

    function _updateSubscription() internal {
        if (active) {
            if (qptr == queue.length) {
                bytes memory payload = abi.encodeWithSignature(
                    'unsubscribe(address)',
                    address(0)
                );
                emit Callback(block.chainid, address(this), GAS_LIMIT, payload);
                active = false;
            }
        } else {
            if (qptr < queue.length) {
                bytes memory payload = abi.encodeWithSignature(
                    'subscribe(address)',
                    address(0)
                );
                emit Callback(block.chainid, address(this), GAS_LIMIT, payload);
                active = true;
            }
        }
    }
}
