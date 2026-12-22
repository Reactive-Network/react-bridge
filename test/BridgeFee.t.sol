// SPDX-License-Identifier: GPL-2.0-or-later

pragma solidity >=0.8.0;

import '../lib/forge-std/src/Test.sol';
import '../lib/openzeppelin-contracts/contracts/token/ERC20/ERC20.sol';
import '../src/Bridge.sol';

contract TestToken is ERC20('Test', 'TEST') {
    function mint(address to, uint256 amount) external {
        _mint(to, amount);
    }

    function burn(uint256 amount) external {
        _burn(msg.sender, amount);
    }

    function burn(address from, uint256 amount) external {
        _burn(from, amount);
    }
}

contract BridgeFeeTest is Test {
    uint256 constant GAS_FEE = 1_000_000;
    uint256 constant MAX_FEE = 0.002 ether;
    uint256 constant AMOUNT = 1 ether;
    bytes constant INSUFFICIENT_FEE = 'Insufficient fee paid for bridging - pay max_fee(), the excess is refunded';

    TestToken token;
    Bridge bridge;
    address user = address(0xBEEF);

    function setUp() public {
        token = new TestToken();
        bridge = new Bridge(
            address(0xCA11),
            2,
            false,
            10,
            IERC20ForciblyMintableBurnable(address(token)),
            true,
            false,
            0,
            0,
            GAS_FEE,
            MAX_FEE
        );
        token.mint(user, AMOUNT);
        vm.deal(user, 1 ether);
        vm.prank(user);
        token.approve(address(bridge), AMOUNT);
        vm.fee(0.1 gwei);
        vm.txGasPrice(0.1 gwei);
    }

    function _bridge(uint256 value) internal {
        vm.prank(user);
        bridge.bridge{ value: value }(1, user, AMOUNT);
    }

    function _assertCharged(uint256 fee) internal {
        assertEq(address(bridge).balance, fee);
        assertEq(user.balance, 1 ether - fee);
        assertEq(token.balanceOf(address(bridge)), AMOUNT);
    }

    function test_ChargesBaseFeeAndRefundsExcess() public {
        _bridge(MAX_FEE);
        _assertCharged(0.1 gwei * GAS_FEE);
    }

    function test_IgnoresInflatedPriorityFee() public {
        vm.txGasPrice(500 gwei);
        _bridge(MAX_FEE);
        _assertCharged(0.1 gwei * GAS_FEE);
    }

    function test_CapsFeeOnBaseFeeSpike() public {
        vm.fee(300 gwei);
        vm.txGasPrice(300 gwei);
        _bridge(MAX_FEE);
        _assertCharged(MAX_FEE);
    }

    function testFuzz_MaxFeeIsAlwaysSufficient(uint48 base_fee, uint48 tip) public {
        vm.fee(base_fee);
        vm.txGasPrice(uint256(base_fee) + tip);
        _bridge(MAX_FEE);
        uint256 fee = uint256(base_fee) * GAS_FEE;
        _assertCharged(fee < MAX_FEE ? fee : MAX_FEE);
    }

    function test_AcceptsExactFee() public {
        _bridge(0.1 gwei * GAS_FEE);
        _assertCharged(0.1 gwei * GAS_FEE);
    }

    function test_RevertsOnUnderpayment() public {
        vm.expectRevert(INSUFFICIENT_FEE);
        _bridge(0.1 gwei * GAS_FEE - 1);
    }

    function test_RevertsOnUnderpaymentAboveCap() public {
        vm.fee(300 gwei);
        vm.txGasPrice(300 gwei);
        vm.expectRevert(INSUFFICIENT_FEE);
        _bridge(MAX_FEE - 1);
    }

    function test_OwnerUpdatesGasFee() public {
        bridge.setGasFee(2_000_000, 0.004 ether);
        assertEq(bridge.gas_fee(), 2_000_000);
        assertEq(bridge.max_fee(), 0.004 ether);
        _bridge(0.004 ether);
        _assertCharged(0.1 gwei * 2_000_000);
    }

    function test_OnlyOwnerUpdatesGasFee() public {
        vm.prank(user);
        vm.expectRevert(bytes('Not authorized'));
        bridge.setGasFee(1, 1);
    }
}
