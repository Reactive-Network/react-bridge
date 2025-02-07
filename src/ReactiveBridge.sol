// SPDX-License-Identifier: GPL-2.0-or-later

pragma solidity >=0.8.0;

import '../lib/reactive-lib/src/abstract-base/AbstractReactive.sol';
import '../lib/reactive-lib/src/abstract-base/AbstractCallback.sol';
import './AbstractDispenser.sol';
import './AbstractFeeCalculator.sol';
import './AbstractBridgehead.sol';
import './BridgeLib.sol';

contract ReactiveBridge is AbstractReactive, AbstractCallback, AbstractDispenser, AbstractFeeCalculator, AbstractBridgehead {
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
        address recipient,
        uint256 uniqueish_2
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

    uint256 private constant SEND_MESSAGE_TOPIC = 0x515ecca4e3a25214f2d17af82820d5150f4177ef4737feb74011911a663878e8;
    uint256 private constant CANCEL_MESSAGE_TOPIC = 0xaa5ee891efdb16509e5c26238b3a0421e09aaf37228edf59c08ace903c651d05;
    uint256 private constant RETRY_TOPIC = 0xd7b9f8f2f5e23d9b6123aa07153e0b4d9fa0e811019e4db423e03041a9fb3dff;
    uint256 private constant DELIVERED_TOPIC = 0x553ade5961fa67ae566d642984877a866ac07eeec7e1edca1c242032c88f2afd;
    uint256 private constant FAILED_TOPIC = 0x4abf673e0871405fda6e0cd5b90552b2d456f5f9aa1f2e38923123e455033095;

    uint256 private constant INITIAL_MESSAGE_TOPIC = 0x8c89ba8c334cb1a0c05b1099dbb401cb818564b8e10b81d0ae78c1c512fda8c0;
    uint256 private constant CONFIRMATION_TOPIC = 0x82a6f338b2afeb24efc15f5a68e65a31960ce16b4581a1894be8f4547a6a6992;
    uint256 private constant REJECTION_TOPIC = 0x12f9401f332d409c70cbc2009ee74b1b2473605e711adab4afa955982b26922e;
    uint256 private constant CONFIRMATION_REQUEST_TOPIC = 0x0e668991dc806b96bad9c4cea098fe1f66697f2b765d9628556fa06a5e3ffeb5;
    uint256 private constant DELIVERY_CONFIRMATION_TOPIC = 0xe56d80fb0ff2f929966227056120d5fee57f98d0b057c1b4fb9286f03eeba057;
    uint256 private constant DELIVERY_REJECTION_TOPIC = 0x2345a5b1451246d78b6e58ce955817f26b2b57784f56aa04c95395f4d275d675;

    uint256 private constant RN_CHAIN_ID = 5318008;

    uint64 private constant GAS_LIMIT = 1000000;

    uint256 chain_id;
    address bridge_addr;

    bool allow_bridging;

    constructor(
        uint256 _chain_id,
        address _bridge_addr,
        uint8 _confirmations,
        bool _allow_cancellations,
        uint256 _cancellation_threshold,
        uint256 _fixed_fee,
        uint256 _perc_fee,
        bool _allow_bridging
    ) AbstractCallback(
        address(SERVICE_ADDR)
    ) AbstractFeeCalculator(
        _fixed_fee,
        _perc_fee
    ) AbstractBridgehead(
        _confirmations,
        _allow_cancellations,
        _cancellation_threshold
    ) payable {
        chain_id = _chain_id;
        bridge_addr = _bridge_addr;
        allow_bridging = _allow_bridging;
        if (!vm) {
            service.subscribe(
                chain_id,
                bridge_addr,
                INITIAL_MESSAGE_TOPIC,
                REACTIVE_IGNORE,
                REACTIVE_IGNORE,
                REACTIVE_IGNORE
            );
            service.subscribe(
                chain_id,
                bridge_addr,
                CONFIRMATION_TOPIC,
                REACTIVE_IGNORE,
                REACTIVE_IGNORE,
                REACTIVE_IGNORE
            );
            service.subscribe(
                chain_id,
                bridge_addr,
                REJECTION_TOPIC,
                REACTIVE_IGNORE,
                REACTIVE_IGNORE,
                REACTIVE_IGNORE
            );
            service.subscribe(
                chain_id,
                bridge_addr,
                CONFIRMATION_REQUEST_TOPIC,
                REACTIVE_IGNORE,
                REACTIVE_IGNORE,
                REACTIVE_IGNORE
            );
            service.subscribe(
                chain_id,
                bridge_addr,
                DELIVERY_CONFIRMATION_TOPIC,
                REACTIVE_IGNORE,
                REACTIVE_IGNORE,
                REACTIVE_IGNORE
            );
            service.subscribe(
                chain_id,
                bridge_addr,
                DELIVERY_REJECTION_TOPIC,
                REACTIVE_IGNORE,
                REACTIVE_IGNORE,
                REACTIVE_IGNORE
            );

            service.subscribe(
                RN_CHAIN_ID,
                address(this),
                SEND_MESSAGE_TOPIC,
                REACTIVE_IGNORE,
                REACTIVE_IGNORE,
                REACTIVE_IGNORE
            );
            service.subscribe(
                RN_CHAIN_ID,
                address(this),
                CANCEL_MESSAGE_TOPIC,
                REACTIVE_IGNORE,
                REACTIVE_IGNORE,
                REACTIVE_IGNORE
            );
            service.subscribe(
                RN_CHAIN_ID,
                address(this),
                RETRY_TOPIC,
                REACTIVE_IGNORE,
                REACTIVE_IGNORE,
                REACTIVE_IGNORE
            );
            service.subscribe(
                RN_CHAIN_ID,
                address(this),
                DELIVERED_TOPIC,
                REACTIVE_IGNORE,
                REACTIVE_IGNORE,
                REACTIVE_IGNORE
            );
            service.subscribe(
                RN_CHAIN_ID,
                address(this),
                REJECTION_TOPIC,
                REACTIVE_IGNORE,
                REACTIVE_IGNORE,
                REACTIVE_IGNORE
            );
        }
    }

    // Outbox methods

    function bridge(uint256 uniqueish, address recipient) external payable {
        require(allow_bridging, 'Bridging not allowed');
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

    function retry(uint256 uniqueish, uint256 index, address sender, uint256 amount, uint256 uniqueish_2) external {
        emit Retry(
            uniqueish,
            index,
            amount,
            sender,
            msg.sender,
            uniqueish_2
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
        bool success;
        uint256 amountMinusFee = amount - _computeFee(amount);
        if (address(this).balance >= amountMinusFee) {
            (success,) = payable(recipient).call{ value: amountMinusFee }(new bytes(0));
        }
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

    function react(LogRecord calldata log) external vmOnly {
        if (log.topic_0 == SEND_MESSAGE_TOPIC) {
            (address sender, address recipient) = abi.decode(log.data, (address, address));
            MessageId memory message = MessageId({
                tx: log.topic_1,
                index: log.topic_2,
                amount: log.topic_3,
                sender: sender,
                recipient: recipient
            });
            _sendMessage(message);
        } else if (log.topic_0 == CANCEL_MESSAGE_TOPIC) {
            (address sender, address recipient) = abi.decode(log.data, (address, address));
            MessageId memory message = MessageId({
                tx: log.topic_1,
                index: log.topic_2,
                amount: log.topic_3,
                sender: sender,
                recipient: recipient
            });
            _cancelMessage(message);
        } else if (log.topic_0 == RETRY_TOPIC) {
            (address sender, address recipient, uint256 uniqueish_2) = abi.decode(log.data, (address, address, uint256));
            MessageId memory message = MessageId({
                tx: log.topic_1,
                index: log.topic_2,
                amount: log.topic_3,
                sender: sender,
                recipient: recipient
            });
            _retry(_genId(uniqueish_2), message);
        } else if (log.topic_0 == DELIVERED_TOPIC) {
            (address sender, address recipient) = abi.decode(log.data, (address, address));
            MessageId memory message = MessageId({
                tx: log.topic_1,
                index: log.topic_2,
                amount: log.topic_3,
                sender: sender,
                recipient: recipient
            });
            _confirmDelivery(message);
        } else if (log.topic_0 == FAILED_TOPIC) {
            (address sender, address recipient) = abi.decode(log.data, (address, address));
            MessageId memory message = MessageId({
                tx: log.topic_1,
                index: log.topic_2,
                amount: log.topic_3,
                sender: sender,
                recipient: recipient
            });
            _rejectDelivery(message);
        } else if (log.topic_0 == INITIAL_MESSAGE_TOPIC) {
            (address sender, address recipient) = abi.decode(log.data, (address, address));
            MessageId memory message = MessageId({
                tx: log.topic_1,
                index: log.topic_2,
                amount: log.topic_3,
                sender: sender,
                recipient: recipient
            });
            _processInitialMessage(_genId(log.topic_1), message);
        } else if (log.topic_0 == CONFIRMATION_TOPIC) {
            (uint256 amount, address sender, address recipient) = abi.decode(log.data, (uint256, address, address));
            MessageId memory message = MessageId({
                tx: log.topic_2,
                index: log.topic_3,
                amount: amount,
                sender: sender,
                recipient: recipient
            });
            _processConfirmation(log.topic_1, _genId(log.topic_1), message);
        } else if (log.topic_0 == REJECTION_TOPIC) {
            (uint256 amount, address sender, address recipient) = abi.decode(log.data, (uint256, address, address));
            MessageId memory message = MessageId({
                tx: log.topic_2,
                index: log.topic_3,
                amount: amount,
                sender: sender,
                recipient: recipient
            });
            _processRejection(log.topic_1, message);
        } else if (log.topic_0 == CONFIRMATION_REQUEST_TOPIC) {
            (uint256 amount, address sender, address recipient) = abi.decode(log.data, (uint256, address, address));
            MessageId memory message = MessageId({
                tx: log.topic_2,
                index: log.topic_3,
                amount: amount,
                sender: sender,
                recipient: recipient
            });
            _processConfirmationRequest(log.topic_1, message);
        } else if (log.topic_0 == DELIVERY_CONFIRMATION_TOPIC) {
            (address sender, address recipient) = abi.decode(log.data, (address, address));
            MessageId memory message = MessageId({
                tx: log.topic_1,
                index: log.topic_2,
                amount: log.topic_3,
                sender: sender,
                recipient: recipient
            });
            _processDeliveryConfirmation(message);
        } else if (log.topic_0 == DELIVERY_REJECTION_TOPIC) {
            (address sender, address recipient) = abi.decode(log.data, (address, address));
            MessageId memory message = MessageId({
                tx: log.topic_1,
                index: log.topic_2,
                amount: log.topic_3,
                sender: sender,
                recipient: recipient
            });
            _processDeliveryRejection(message);
        }
    }
}
