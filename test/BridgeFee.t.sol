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
    uint256 constant GAS_FEE = 1_200_000;
    uint256 constant AMOUNT = 1 ether;
    bytes constant INSUFFICIENT_FEE = 'Insufficient fee paid for bridging - pay at least block.basefee times gas_fee()';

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
            GAS_FEE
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

    /// @dev Value recommended to the clients in README.
    function _quote(uint256 base_fee) internal pure returns (uint256) {
        uint256 scaled = 3 * base_fee;
        uint256 shifted = base_fee + 2 gwei;
        return GAS_FEE * (scaled > shifted ? scaled : shifted);
    }

    function test_ChargesBaseFeeAndRefundsExcess() public {
        _bridge(_quote(0.1 gwei));
        _assertCharged(0.1 gwei * GAS_FEE);
    }

    function test_IgnoresInflatedPriorityFee() public {
        vm.txGasPrice(500 gwei);
        _bridge(0.1 gwei * GAS_FEE);
        _assertCharged(0.1 gwei * GAS_FEE);
    }

    function test_ChargesFullFeeOnBaseFeeSpike() public {
        vm.fee(100 gwei);
        vm.txGasPrice(100 gwei);
        _bridge(_quote(100 gwei));
        _assertCharged(100 gwei * GAS_FEE);
    }

    function test_RevertsOnUnderpayment() public {
        vm.expectRevert(INSUFFICIENT_FEE);
        _bridge(0.1 gwei * GAS_FEE - 1);
    }

    function test_RevertsOnStaleValueAfterSpike() public {
        uint256 value = _quote(0.1 gwei);
        vm.fee(100 gwei);
        vm.txGasPrice(100 gwei);
        vm.expectRevert(INSUFFICIENT_FEE);
        _bridge(value);
    }

    /// @dev The recommended value must survive 9 consecutive blocks of maximum base fee growth, whatever the priority fee.
    function testFuzz_QuoteCoversBaseFeeGrowth(uint256 base_fee, uint48 tip) public {
        base_fee = bound(base_fee, 0, 1000 gwei);
        uint256 value = _quote(base_fee);
        for (uint256 i = 0; i != 9; ++i) {
            uint256 delta = base_fee / 8;
            base_fee += delta > 0 ? delta : 1;
        }
        vm.deal(user, 10 ether);
        vm.fee(base_fee);
        vm.txGasPrice(base_fee + tip);
        _bridge(value);
        assertEq(address(bridge).balance, base_fee * GAS_FEE);
        assertEq(user.balance, 10 ether - base_fee * GAS_FEE);
    }

    function test_OwnerUpdatesGasFee() public {
        bridge.setGasFee(2_000_000);
        assertEq(bridge.gas_fee(), 2_000_000);
        _bridge(1 ether);
        _assertCharged(0.1 gwei * 2_000_000);
    }

    function test_OnlyOwnerUpdatesGasFee() public {
        vm.prank(user);
        vm.expectRevert(bytes('Not authorized'));
        bridge.setGasFee(1);
    }
}
