// SPDX-License-Identifier: GPL-2.0-or-later

pragma solidity >=0.8.0;

abstract contract AbstractBridgehead {
    enum MessageStatus {
        NONE,
        REJECTED,
        PENDING,
        DELIVERING,
        DELIVERED
    }

    enum RequestStatus {
        NONE,
        SENT,
        RECEIVED
    }

    struct MessageId {
        uint256 tx;
        uint256 index;
        uint256 amount;
        address sender;
        address recipient;
    }

    struct MessageState {
        MessageStatus status;
        uint8 confirmations;
        uint256 last_touched;
        mapping (uint256 => RequestStatus) seen;
    }

    uint256 private constant INIT_SUBMSG_ID = 0;
    uint256 private constant REJECTED_SUBMSG_ID = 0xDEADBEEF;
    uint256 private constant DELIVERING_SUBMSG_ID = 0xCAFEBABE;
    uint256 private constant DELIVERED_SUBMSG_ID = 0xBEEFCAFE;

    uint8 confirmations;
    bool allow_cancellations;
    uint256 cancellation_threshold;

    mapping (uint256 => MessageState) outbox;
    mapping (uint256 => MessageState) inbox;

    constructor(
        uint8 _confirmations,
        bool _allow_cancellations,
        uint256 _cancellation_threshold
    ) payable {
        confirmations = _confirmations;
        allow_cancellations = _allow_cancellations;
        cancellation_threshold = _cancellation_threshold;
    }

    // Outbox side methods

    function _sendInitialMessage(MessageId memory id) virtual internal;
    function _sendConfirmation(uint256 submsg_id, MessageId memory id) virtual internal;
    function _sendRejection(uint256 submsg_id, MessageId memory id) virtual internal;
    function _returnMessage(MessageId memory id) virtual internal;
    function _finalizeMessage(MessageId memory id) virtual internal;

    function _sendMessage(MessageId memory id) internal {
        MessageState storage state = outbox[_hashId(id)];
        require(state.status == MessageStatus.NONE, '[SM] Duplicate message ID');
        _touch(state, INIT_SUBMSG_ID, MessageStatus.PENDING, RequestStatus.RECEIVED, false);
        _sendInitialMessage(id);
    }

    function _cancelMessage(MessageId memory id) internal {
        require(allow_cancellations, 'Cancellations not allowed');
        MessageState storage state = outbox[_hashId(id)];
        require(
            state.status == MessageStatus.PENDING && (block.number - state.last_touched) > cancellation_threshold,
            '[CM] Invalid message ID'
        );
        _touch(state, REJECTED_SUBMSG_ID, MessageStatus.REJECTED, RequestStatus.RECEIVED, false);
        _returnMessage(id);
    }

    function _processConfirmationRequest(uint256 submsg_id, MessageId memory id) internal {
        MessageState storage state = outbox[_hashId(id)];
        if (_valid(state, submsg_id, RequestStatus.NONE)) {
            _touch(state, submsg_id, MessageStatus.PENDING, RequestStatus.RECEIVED, true);
            _sendConfirmation(submsg_id, id);
        } else {
            _sendRejection(submsg_id, id);
        }
    }

    function _processDeliveryRejection(MessageId memory id) internal {
        MessageState storage state = outbox[_hashId(id)];
        require(state.status == MessageStatus.PENDING, '[PDR] Invalid message ID');
        _touch(state, REJECTED_SUBMSG_ID, MessageStatus.REJECTED, RequestStatus.RECEIVED, false);
        _returnMessage(id);
    }

    function _processDeliveryConfirmation(MessageId memory id) internal {
        MessageState storage state = outbox[_hashId(id)];
        require(state.status == MessageStatus.PENDING, '[PDC] Invalid message ID');
        _touch(state, DELIVERED_SUBMSG_ID, MessageStatus.DELIVERED, RequestStatus.RECEIVED, false);
        _finalizeMessage(id);
    }

    // Inbox side methods

    function _sendConfirmationRequest(uint256 submsg_id, MessageId memory id) virtual internal;
    function _deliver(MessageId memory id) virtual internal;
    function _sendDeliveryConfirmation(MessageId memory id) virtual internal;
    function _sendDeliveryRejection(MessageId memory id) virtual internal;

    function _processInitialMessage(uint256 submsg_id, MessageId memory id) internal {
        MessageState storage state = inbox[_hashId(id)];
        require(state.status == MessageStatus.NONE, '[PIM] Duplicate message ID');
        _touch(state, INIT_SUBMSG_ID, MessageStatus.PENDING, RequestStatus.RECEIVED, false);
        _requestConfirmation(submsg_id, id);
    }

    function _retry(uint256 submsg_id, MessageId memory id) internal {
        MessageState storage state = inbox[_hashId(id)];
        require(state.status == MessageStatus.PENDING, '[R] Invalid message ID');
        _requestConfirmation(submsg_id, id);
    }

    function _requestConfirmation(uint256 submsg_id, MessageId memory id) internal {
        MessageState storage state = inbox[_hashId(id)];
        if (_valid(state, submsg_id, RequestStatus.NONE)) {
            _touch(state, submsg_id, MessageStatus.PENDING, RequestStatus.SENT, false);
            _sendConfirmationRequest(submsg_id, id);
        }
    }

    function _processConfirmation(uint256 submsg_id, uint256 new_submsg_id, MessageId memory id) internal {
        MessageState storage state = inbox[_hashId(id)];
        if (_valid(state, submsg_id, RequestStatus.SENT)) {
            _touch(state, submsg_id, MessageStatus.PENDING, RequestStatus.RECEIVED, true);
            if (state.confirmations >= confirmations) {
                _touch(state, DELIVERING_SUBMSG_ID, MessageStatus.DELIVERING, RequestStatus.RECEIVED, false);
                _deliver(id);
            } else {
                _requestConfirmation(new_submsg_id, id);
            }
        }
    }

    function _processRejection(uint256 submsg_id, MessageId memory id) internal {
        MessageState storage state = inbox[_hashId(id)];
        if (_valid(state, submsg_id, RequestStatus.SENT)) {
            _touch(state, REJECTED_SUBMSG_ID, MessageStatus.REJECTED, RequestStatus.RECEIVED, false);
            _rejectDelivery(id);
        }
    }

    function _confirmDelivery(MessageId memory id) internal {
        MessageState storage state = inbox[_hashId(id)];
        require(state.status == MessageStatus.DELIVERING, '[CD] Invalid message ID');
        _touch(state, DELIVERED_SUBMSG_ID, MessageStatus.DELIVERED, RequestStatus.RECEIVED, false);
        _sendDeliveryConfirmation(id);
    }

    function _rejectDelivery(MessageId memory id) internal {
        MessageState storage state = inbox[_hashId(id)];
        require(state.status == MessageStatus.DELIVERING, '[RD] Invalid message ID');
        _touch(state, REJECTED_SUBMSG_ID, MessageStatus.REJECTED, RequestStatus.RECEIVED, false);
        _sendDeliveryRejection(id);
    }

    // Common methods

    function _touch(
        MessageState storage state,
        uint256 submsg_id,
        MessageStatus status,
        RequestStatus rq_status,
        bool increase_confirmations
    ) private {
        if (state.seen[submsg_id] != RequestStatus.RECEIVED) {
            state.seen[submsg_id] = rq_status;
            state.status = status;
            state.last_touched = block.number;
            if (increase_confirmations) {
                ++state.confirmations;
            }
        }
    }

    function _valid(MessageState storage state, uint256 submsg_id, RequestStatus status) private view returns (bool) {
        return state.status == MessageStatus.PENDING && state.seen[submsg_id] == status;
    }

    function _hashId(MessageId memory id) private pure returns (uint256) {
        return uint256(keccak256(abi.encode(id.tx, id.amount, id.sender, id.recipient)));
    }
}
