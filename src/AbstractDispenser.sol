// SPDX-License-Identifier: GPL-2.0-or-later

pragma solidity >=0.8.0;

import '../lib/openzeppelin-contracts/contracts/token/ERC20/IERC20.sol';

/// @title Abstract base contract implementing ownership and withdrawal of stuck tokens.
contract AbstractDispenser {
    /// @notice Address of the contract's deployer/owner.
    address owner;

    /// @notice Indicates whether the contract is currently active.
    bool active;

    constructor() {
        owner = msg.sender;
        active = true;
    }

    modifier onlyOwner() {
        require(msg.sender == owner, 'Not authorized');
        _;
    }

    modifier onlyActive() {
        require(active, 'Not active right now');
        _;
    }

    /// @notice Allows withdrawal of native or ERC20 tokens on the contract's balance.
    /// @param token Token address, or `0` for native.
    /// @param amount Amount to be withdrawn.
    function withdraw(address token, uint256 amount) external onlyOwner {
        if (token == address(0)) {
            require(address(this).balance >= amount, 'Insufficient funds');
            (bool success,) = payable(msg.sender).call{ value: amount }(new bytes(0));
            require(success, 'Failure');
        } else {
            require(IERC20(token).balanceOf(address(this)) >= amount, 'Insufficient funds');
            IERC20(token).transfer(msg.sender, amount);
        }
    }

    function pause() external onlyOwner onlyActive {
        active = false;
    }

    function unpause() external onlyOwner {
        require(!active, 'Already active');
        active = false;
    }
}
