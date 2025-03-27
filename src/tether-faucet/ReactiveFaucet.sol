// SPDX-License-Identifier: GPL-2.0-or-later

pragma solidity >=0.8.0;

import '../ReactiveBridge.sol';

contract ReactiveFaucet is ReactiveBridge {
    uint8 private constant REQUIRED_CONFIRMATIONS = 1;
    uint256 private constant EXCH_RATE_PRECISION = 1000;

    mapping(address => bool) public feeds;

    uint256 public exch_rate;

    constructor(
        uint256 _reactive_chain_id,
        uint256 _chain_id,
        address _bridge_addr,
        uint256 _exch_rate,
        address[] memory _feeds
    ) ReactiveBridge(
        _reactive_chain_id,
        _chain_id,
        _bridge_addr,
        REQUIRED_CONFIRMATIONS,
        false,
        1_000_000,
        0,
        0,
        false
    ) payable {
        require(_exch_rate > 0, 'Invalid exchange rate');
        exch_rate = _exch_rate;
        for (uint256 ix = 0; ix != _feeds.length; ++ix) {
            feeds[_feeds[ix]] = true;
        }
    }

    modifier onlyFeeds() {
        require(feeds[msg.sender], 'Not authorized');
        _;
    }

    function addFeeds(address[] calldata _feeds) external onlyOwner {
        for (uint256 ix = 0; ix != _feeds.length; ++ix) {
            feeds[_feeds[ix]] = true;
        }
    }

    function removeFeeds(address[] calldata _feeds) external onlyOwner {
        for (uint256 ix = 0; ix != _feeds.length; ++ix) {
            feeds[_feeds[ix]] = false;
        }
    }

    function setExchRate(uint256 _exch_rate) external onlyFeeds {
        require(_exch_rate > 0, 'Invalid exchange rate');
        exch_rate = _exch_rate;
    }

    function calculateAmount(uint256 amount) override internal view returns (uint256) {
        return amount * exch_rate / EXCH_RATE_PRECISION;
    }
}
