// SPDX-License-Identifier: GPL-2.0-or-later

pragma solidity >=0.8.0;

import '../lib/reactive-lib/src/abstract-base/AbstractReactive.sol';
import '../lib/reactive-lib/src/abstract-base/AbstractCallback.sol';
import './AbstractDispenser.sol';
import './AbstractBridgehead.sol';
import './BridgeLib.sol';

contract ReactiveBridge is AbstractReactive, AbstractCallback, AbstractDispenser, AbstractBridgehead {
    event SendMessage(
        uint256 indexed tx,
        uint256 indexed index,
        uint256 indexed amount,
        address sender,
        address recipient
    );

    event CancelMessage(
        uint256 indexed tx,
        uint256 indexed index,
        uint256 indexed amount,
        address sender,
        address recipient
    );

    event Retry(
        uint256 indexed tx,
        uint256 indexed index,
        uint256 indexed amount,
        address sender,
        address recipient
    );

    event Delivered(
        uint256 indexed tx,
        uint256 indexed index,
        uint256 indexed amount,
        address sender,
        address recipient
    );

    event Failed(
        uint256 indexed tx,
        uint256 indexed index,
        uint256 indexed amount,
        address sender,
        address recipient
    );

    // TODO: fixme.
    uint256 private constant SEND_MESSAGE_TOPIC = 0;
    uint256 private constant CANCEL_MESSAGE_TOPIC = 0;
    uint256 private constant RETRY_TOPIC = 0;
    uint256 private constant DELIVERED_TOPIC = 0;
    uint256 private constant FAILED_TOPIC = 0;

    uint256 private constant INITIAL_MESSAGE_TOPIC = 0;
    uint256 private constant CONFIRMATION_TOPIC = 0;
    uint256 private constant REJECTION_TOPIC = 0;
    uint256 private constant CONFIRMATION_REQUEST_TOPIC = 0;
    uint256 private constant DELIVERY_CONFIRMATION_TOPIC = 0;
    uint256 private constant DELIVERY_REJECTION_TOPIC = 0;

    uint256 private constant RN_CHAIN_ID = 5318008;

    uint64 private constant GAS_LIMIT = 1000000;

    uint256 chain_id;
    address bridge_addr;

    constructor(
        uint256 _chain_id,
        address _bridge_addr,
        uint8 _confirmations,
        uint256 _cancellation_threshold
    ) AbstractCallback(address(SERVICE_ADDR)) AbstractBridgehead(_confirmations, _cancellation_threshold) payable {
        chain_id = _chain_id;
        bridge_addr = _bridge_addr;
        if (!vm) {
            service.subscribe(
                chain_id,
                bridge_addr,
                REACTIVE_IGNORE,
                REACTIVE_IGNORE,
                REACTIVE_IGNORE,
                REACTIVE_IGNORE
            );
            service.subscribe(
                RN_CHAIN_ID,
                address(this),
                REACTIVE_IGNORE,
                REACTIVE_IGNORE,
                REACTIVE_IGNORE,
                REACTIVE_IGNORE
            );
        }
    }

    // Outbox methods

    function bridge(uint256 uniqueish, address recipient) external payable {
        uint256 amount = msg.value;
        require(_computeFee(amount) < amount, 'Not enough to cover the fee');
        emit SendMessage(
            uniqueish,
            gasleft(),
            amount,
            msg.sender,
            recipient
        );
    }

    function cancel(uint256 uniqueish, uint256 index, address recipient, uint256 amount) external {
        emit CancelMessage(
            uniqueish,
            index,
            amount,
            msg.sender,
            recipient
        );
    }

    // Outbox callbacks

    function returnMessage(
        address rvm_id,
        uint256 amount,
        address sender
    ) external authorizedSenderOnly rvmIdOnly(rvm_id) {
        require(address(this).balance >= amount, 'Insufficient funds');
        (bool success,) = payable(sender).call{ value: amount }(new bytes(0));
        require(success, 'Failure');
    }

    // Outbox transport

    function _sendInitialMessage(MessageId memory id) override internal {
        bytes memory payload = abi.encodeWithSignature(
            'initialMessage(address,uint256,uint256,uint256,address,address)',
            address(0),
            id.tx,
            id.index,
            id.amount,
            id.sender,
            id.recipient
        );
        emit Callback(chain_id, bridge_addr, GAS_LIMIT, payload);
    }

    function _sendConfirmation(uint256 submsg_id, MessageId memory id) override internal {
        bytes memory payload = abi.encodeWithSignature(
            'confirm(address,uint256,uint256,uint256,uint256,address,address)',
            address(0),
            submsg_id,
            id.tx,
            id.index,
            id.amount,
            id.sender,
            id.recipient
        );
        emit Callback(chain_id, bridge_addr, GAS_LIMIT, payload);
    }

    function _sendRejection(uint256 submsg_id, MessageId memory id) override internal {
        bytes memory payload = abi.encodeWithSignature(
            'reject(address,uint256,uint256,uint256,uint256,address,address)',
            address(0),
            submsg_id,
            id.tx,
            id.index,
            id.amount,
            id.sender,
            id.recipient
        );
        emit Callback(chain_id, bridge_addr, GAS_LIMIT, payload);
    }

    function _returnMessage(MessageId memory id) override internal {
        bytes memory payload = abi.encodeWithSignature(
            'returnMessage(address,uint256,address)',
            address(0),
            id.amount,
            id.sender
        );
        emit Callback(RN_CHAIN_ID, address(this), GAS_LIMIT, payload);
    }

    function _finalizeMessage(MessageId memory id) override internal {
        /* NOP is intentional here. */
    }

    // Inbox methods

    function retry(uint256 uniqueish, uint256 index, address sender, uint256 amount) external {
        emit Retry(
            uniqueish,
            index,
            amount,
            sender,
            msg.sender
        );
    }

    // Inbox callbacks

     function deliver(
        address rvm_id,
        uint256 txh,
        uint256 index,
        uint256 amount,
        address sender,
        address recipient
    ) external authorizedSenderOnly rvmIdOnly(rvm_id) {
        require(address(this).balance >= amount, 'Insufficient funds');
        (bool success,) = payable(recipient).call{ value: amount }(new bytes(0));
        if (success) {
            emit Delivered(txh, index, amount, sender, recipient);
        } else {
            emit Failed(txh, index, amount, sender, recipient);
        }
    }


    // Inbox transport

    function _sendConfirmationRequest(uint256 submsg_id, MessageId memory id) override internal {
        bytes memory payload = abi.encodeWithSignature(
            'requestConfirmation(address,uint256,uint256,uint256,uint256,address,address)',
            address(0),
            submsg_id,
            id.tx,
            id.index,
            id.amount,
            id.sender,
            id.recipient
        );
        emit Callback(chain_id, bridge_addr, GAS_LIMIT, payload);
    }

    function _deliver(MessageId memory id) override internal {
        bytes memory payload = abi.encodeWithSignature(
            'deliver(address,uint256,uint256,uint256,address,address)',
            address(0),
            id.tx,
            id.index,
            id.amount,
            id.sender,
            id.recipient
        );
        emit Callback(RN_CHAIN_ID, address(this), GAS_LIMIT, payload);
    }

    function _sendDeliveryConfirmation(MessageId memory id) override internal {
        bytes memory payload = abi.encodeWithSignature(
            'confirmDelivery(address,uint256,uint256,uint256,address,address)',
            address(0),
            id.tx,
            id.index,
            id.amount,
            id.sender,
            id.recipient
        );
        emit Callback(chain_id, bridge_addr, GAS_LIMIT, payload);
    }

    function _sendDeliveryRejection(MessageId memory id) override internal {
        bytes memory payload = abi.encodeWithSignature(
            'rejectDelivery(address,uint256,uint256,uint256,address,address)',
            address(0),
            id.tx,
            id.index,
            id.amount,
            id.sender,
            id.recipient
        );
        emit Callback(chain_id, bridge_addr, GAS_LIMIT, payload);
    }

    // Reactive part

    function react(
        uint256 /* chain_id */,
        address /* _contract */,
        uint256 topic_0,
        uint256 topic_1,
        uint256 topic_2,
        uint256 topic_3,
        bytes calldata data,
        uint256 /* block_number */,
        uint256 /* op_code */
    ) external vmOnly {
        if (topic_0 == SEND_MESSAGE_TOPIC) {
            (address sender, address recipient) = abi.decode(data, (address, address));
            MessageId memory message = MessageId({
                tx: topic_1,
                index: topic_2,
                amount: topic_3,
                sender: sender,
                recipient: recipient
            });
            _sendMessage(message);
        } else if (topic_0 == CANCEL_MESSAGE_TOPIC) {
            (address sender, address recipient) = abi.decode(data, (address, address));
            MessageId memory message = MessageId({
                tx: topic_1,
                index: topic_2,
                amount: topic_3,
                sender: sender,
                recipient: recipient
            });
            _cancelMessage(message);
        } else if (topic_0 == RETRY_TOPIC) {
            (address sender, address recipient) = abi.decode(data, (address, address));
            MessageId memory message = MessageId({
                tx: topic_1,
                index: topic_2,
                amount: topic_3,
                sender: sender,
                recipient: recipient
            });
            _retry(_genId(topic_1), message);
        } else if (topic_0 == DELIVERED_TOPIC) {
            (address sender, address recipient) = abi.decode(data, (address, address));
            MessageId memory message = MessageId({
                tx: topic_1,
                index: topic_2,
                amount: topic_3,
                sender: sender,
                recipient: recipient
            });
            _confirmDelivery(message);
        } else if (topic_0 == FAILED_TOPIC) {
            (address sender, address recipient) = abi.decode(data, (address, address));
            MessageId memory message = MessageId({
                tx: topic_1,
                index: topic_2,
                amount: topic_3,
                sender: sender,
                recipient: recipient
            });
            _rejectDelivery(message);
        } else if (topic_0 == INITIAL_MESSAGE_TOPIC) {
            (address sender, address recipient) = abi.decode(data, (address, address));
            MessageId memory message = MessageId({
                tx: topic_1,
                index: topic_2,
                amount: topic_3,
                sender: sender,
                recipient: recipient
            });
            _processInitialMessage(_genId(topic_1), message);
        } else if (topic_0 == CONFIRMATION_TOPIC) {
            (uint256 amount, address sender, address recipient) = abi.decode(data, (uint256, address, address));
            MessageId memory message = MessageId({
                tx: topic_2,
                index: topic_3,
                amount: amount,
                sender: sender,
                recipient: recipient
            });
            _processConfirmation(topic_1, _genId(topic_1), message);
        } else if (topic_0 == REJECTION_TOPIC) {
            (uint256 amount, address sender, address recipient) = abi.decode(data, (uint256, address, address));
            MessageId memory message = MessageId({
                tx: topic_2,
                index: topic_3,
                amount: amount,
                sender: sender,
                recipient: recipient
            });
            _processRejection(topic_1, message);
        } else if (topic_0 == CONFIRMATION_REQUEST_TOPIC) {
            (uint256 amount, address sender, address recipient) = abi.decode(data, (uint256, address, address));
            MessageId memory message = MessageId({
                tx: topic_2,
                index: topic_3,
                amount: amount,
                sender: sender,
                recipient: recipient
            });
            _processConfirmationRequest(topic_1, message);
        } else if (topic_0 == DELIVERY_CONFIRMATION_TOPIC) {
            (address sender, address recipient) = abi.decode(data, (address, address));
            MessageId memory message = MessageId({
                tx: topic_1,
                index: topic_2,
                amount: topic_3,
                sender: sender,
                recipient: recipient
            });
            _processDeliveryConfirmation(message);
        } else if (topic_0 == DELIVERY_REJECTION_TOPIC) {
            (address sender, address recipient) = abi.decode(data, (address, address));
            MessageId memory message = MessageId({
                tx: topic_1,
                index: topic_2,
                amount: topic_3,
                sender: sender,
                recipient: recipient
            });
            _processDeliveryRejection(message);
        }
    }
}
