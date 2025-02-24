// SPDX-License-Identifier: GPL-2.0-or-later

pragma solidity >=0.8.0;

/// @title Abstract base contract implementing the abstract message transport protocol.
/// @dev Specific bridge implementation must implement concrete cross-chain transport.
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

    /// @notice Number of active sender confirmation. required to fully confirm the delivery.
    uint8 confirmations;

    /// @notice Inddicates whether message cancellations are allowed.
    bool allow_cancellations;

    /// @notice Allowed cancellation threshold since last activity (in blocks).
    uint256 cancellation_threshold;

    /// @notice Maps outgoing message IDs to message states.
    mapping (uint256 => MessageState) outbox;

    /// @notice Maps incoming message IDs to message states.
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

    /// @notice Implementing classes must implement delivery of the initial message.
    /// @param id Original message ID.
    function _sendInitialMessage(MessageId memory id) virtual internal;

    /// @notice Implementing classes must implement delivery of message confirmation.
    /// @param submsg_id Current message ID in the confirmation chain.
    /// @param id Original message ID.
    function _sendConfirmation(uint256 submsg_id, MessageId memory id) virtual internal;

    /// @notice Implementing classes must implement delivery of message rejection.
    /// @param submsg_id Current message ID in the confirmation chain.
    /// @param id Original message ID.
    function _sendRejection(uint256 submsg_id, MessageId memory id) virtual internal;

    /// @notice Implementing classes must implement returning of rejected messages.
    /// @param id Original message ID.
    function _returnMessage(MessageId memory id) virtual internal;

    /// @notice Implementing classes must implement returning of finalization of delivered messages (if required).
    /// @param id Original message ID.
    function _finalizeMessage(MessageId memory id) virtual internal;

    /// @notice Checks for duplicates, updates the message state, and triggers the delivery of the initial message.
    /// @param id Original message ID.
    function _sendMessage(MessageId memory id) internal {
        MessageState storage state = outbox[_hashId(id)];
        require(state.status == MessageStatus.NONE, '[SM] Duplicate message ID');
        _touch(state, INIT_SUBMSG_ID, MessageStatus.PENDING, RequestStatus.RECEIVED, false);
        _sendInitialMessage(id);
    }

    /// @notice Cancels the outgoing message if possible.
    /// @param id Original message ID.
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

    /// @notice Verifies the incoming confirmation request, and sends confirmation or rejection as appropriate.
    /// @param submsg_id Current message ID in the confirmation chain.
    /// @param id Original message ID.
    function _processConfirmationRequest(uint256 submsg_id, MessageId memory id) internal {
        MessageState storage state = outbox[_hashId(id)];
        if (_valid(state, submsg_id, RequestStatus.NONE)) {
            _touch(state, submsg_id, MessageStatus.PENDING, RequestStatus.RECEIVED, true);
            _sendConfirmation(submsg_id, id);
        } else {
            _sendRejection(submsg_id, id);
        }
    }

    /// @notice Processes the delivery rejection of a given message, initiates message retun if verified..
    /// @param id Original message ID.
    function _processDeliveryRejection(MessageId memory id) internal {
        MessageState storage state = outbox[_hashId(id)];
        require(state.status == MessageStatus.PENDING, '[PDR] Invalid message ID');
        _touch(state, REJECTED_SUBMSG_ID, MessageStatus.REJECTED, RequestStatus.RECEIVED, false);
        _returnMessage(id);
    }

    /// @notice Processes the delivery confirmation of a given message, initiates message finalization if verified..
    /// @param id Original message ID.
    function _processDeliveryConfirmation(MessageId memory id) internal {
        MessageState storage state = outbox[_hashId(id)];
        require(state.status == MessageStatus.PENDING, '[PDC] Invalid message ID');
        _touch(state, DELIVERED_SUBMSG_ID, MessageStatus.DELIVERED, RequestStatus.RECEIVED, false);
        _finalizeMessage(id);
    }

    // Inbox side methods

    /// @notice Implementing classes must implement sending of confirmation requests.
    /// @param submsg_id Current message ID in the confirmation chain.
    /// @param id Original message ID.
    function _sendConfirmationRequest(uint256 submsg_id, MessageId memory id) virtual internal;

    /// @notice Implementing classes must implement the final message delivery.
    /// @param id Original message ID.
    function _deliver(MessageId memory id) virtual internal;

    /// @notice Implementing classes must implement the transport of delivery confirmations.
    /// @param id Original message ID.
    function _sendDeliveryConfirmation(MessageId memory id) virtual internal;

    /// @notice Implementing classes must implement the transport of delivery rejections.
    /// @param id Original message ID.
    function _sendDeliveryRejection(MessageId memory id) virtual internal;

    /// @notice Processes the initial message request, initiates the sending of initial confirmation requests.
    /// @param submsg_id Current message ID in the confirmation chain.
    /// @param id Original message ID.
    function _processInitialMessage(uint256 submsg_id, MessageId memory id) internal {
        MessageState storage state = inbox[_hashId(id)];
        require(state.status == MessageStatus.NONE, '[PIM] Duplicate message ID');
        _touch(state, INIT_SUBMSG_ID, MessageStatus.PENDING, RequestStatus.RECEIVED, false);
        _requestConfirmation(submsg_id, id);
    }

    /// @notice Allows to retry the delivery of stuck messages by requesting additional confirmations.
    /// @param submsg_id Current message ID in the confirmation chain.
    /// @param id Original message ID.
    function _retry(uint256 submsg_id, MessageId memory id) internal {
        MessageState storage state = inbox[_hashId(id)];
        require(state.status == MessageStatus.PENDING, '[R] Invalid message ID');
        _requestConfirmation(submsg_id, id);
    }

    /// @notice Requests the message confirmation from the outbox side of the bridge.
    /// @param submsg_id Current message ID in the confirmation chain.
    /// @param id Original message ID.
    function _requestConfirmation(uint256 submsg_id, MessageId memory id) internal {
        MessageState storage state = inbox[_hashId(id)];
        if (_valid(state, submsg_id, RequestStatus.NONE)) {
            _touch(state, submsg_id, MessageStatus.PENDING, RequestStatus.SENT, false);
            _sendConfirmationRequest(submsg_id, id);
        }
    }

    /// @notice Processed incoming message confirmation, requesting additional confirmation if needed, or delivering the message.
    /// @param submsg_id Current message ID in the confirmation chain.
    /// @param new_submsg_id Next message ID in the confirmation chain.
    /// @param id Original message ID.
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

    /// @notice Processes incoming message rejection.
    /// @param submsg_id Current message ID in the confirmation chain.
    /// @param id Original message ID.
    function _processRejection(uint256 submsg_id, MessageId memory id) internal {
        MessageState storage state = inbox[_hashId(id)];
        if (_valid(state, submsg_id, RequestStatus.SENT)) {
            _touch(state, DELIVERING_SUBMSG_ID, MessageStatus.DELIVERING, RequestStatus.RECEIVED, false);
            _rejectDelivery(id);
        }
    }

    /// @notice Triggers the transport of delivery confirmation to the outbox.
    /// @param id Original message ID.
    function _confirmDelivery(MessageId memory id) internal {
        MessageState storage state = inbox[_hashId(id)];
        require(state.status == MessageStatus.DELIVERING, '[CD] Invalid message ID');
        _touch(state, DELIVERED_SUBMSG_ID, MessageStatus.DELIVERED, RequestStatus.RECEIVED, false);
        _sendDeliveryConfirmation(id);
    }

    /// @notice Triggers the transport of delivery rejection to the outbox.
    /// @param id Original message ID.
    function _rejectDelivery(MessageId memory id) internal {
        MessageState storage state = inbox[_hashId(id)];
        require(state.status == MessageStatus.DELIVERING, '[RD] Invalid message ID');
        _touch(state, REJECTED_SUBMSG_ID, MessageStatus.REJECTED, RequestStatus.RECEIVED, false);
        _sendDeliveryRejection(id);
    }

    // Common methods

    /// @notice Update the message and submessage state.
    /// @param state Current message state.
    /// @param submsg_id Message ID of the current message in the confirmation chain.
    /// @param status New message status.
    /// @param rq_status New sub-message (confirmation request/confirmation) status.
    /// @param increase_confirmations Indicates whether the number of sent/received confirmations should be increased.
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

    /// @notice Checks the validity of the current message state in accordance with provided parameters.
    /// @param state Message state to be checked.
    /// @param submsg_id Sub-message ID in the confirmation chain.
    /// @param status Expected sub-message status.
    /// @return Indicates whether the state matches expectations.
    function _valid(MessageState storage state, uint256 submsg_id, RequestStatus status) private view returns (bool) {
        return state.status == MessageStatus.PENDING && state.seen[submsg_id] == status;
    }

    /// @notice Computes the mapping key from the message.
    /// @param id Message to be processed.
    /// @return Mapping key for inbox/outbox.
    function _hashId(MessageId memory id) private pure returns (uint256) {
        return uint256(keccak256(abi.encode(id.tx, id.amount, id.sender, id.recipient)));
    }
}
