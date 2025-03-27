
```bash
forge create --rpc-url $SEPOLIA_RPC --private-key $SEPOLIA_PRIVATE_KEY src/WrappedReact.sol:WrappedReact

export USDT_ADDR=0x3e8a9aE382CB5ac7856Ba8d84E116F16919BF68C

cast send --rpc-url $SEPOLIA_RPC --private-key $SEPOLIA_PRIVATE_KEY $USDT_ADDR "authorizeMinter(address)" 0xafefa3fec75598e868b8527231db8c431e51c2ae # substitute your address

cast send --rpc-url $SEPOLIA_RPC --private-key $SEPOLIA_PRIVATE_KEY $USDT_ADDR "mint(address,uint256)" 0xafefa3fec75598e868b8527231db8c431e51c2ae 100ether # substitute your address

forge create --rpc-url $SEPOLIA_RPC --private-key $SEPOLIA_PRIVATE_KEY src/tether-faucet/Faucet.sol:Faucet --value 0.2ether --constructor-args $SEPOLIA_CALLBACK_PROXY_ADDR $USDT_ADDR 10000 100 2ether 1.5ether

export FCT_ADDR=0xA19213b237BA45EbEFc0bee58a850236A828F92c

forge create --legacy --rpc-url $REACTIVE_RPC --private-key $SEPOLIA_PRIVATE_KEY src/tether-faucet/ReactiveFaucet.sol:ReactiveFaucet --constructor-args 5318008 11155111 $FCT_ADDR 100 [0xafefa3fec75598e868b8527231db8c431e51c2ae] # substitute your address

export RFCT_ADDR=0xF37652D7aF808287DEB26dDcb400352d8BA012Ef

# TEST

cast send --rpc-url $SEPOLIA_RPC --private-key $SEPOLIA_PRIVATE_KEY $USDT_ADDR "approve(address,uint256)" $FCT_ADDR 10ether

cast send --rpc-url $SEPOLIA_RPC --private-key $SEPOLIA_PRIVATE_KEY $FCT_ADDR "bridge(uint256,address,uint256)" 327676532 0xafefa3fec75598e868b8527231db8c431e51c2ae 3ether --value 0.2ether # gen. random uniqueish & substitute your address

# EXPECTED: revert, Address amount exceeded

cast send --rpc-url $SEPOLIA_RPC --private-key $SEPOLIA_PRIVATE_KEY $FCT_ADDR "bridge(uint256,address,uint256)" 327676532 0xafefa3fec75598e868b8527231db8c431e51c2ae 1.5ether --value 0.2ether # gen. random uniqueish & substitute your address

# EXPECTED: success

# DAMMIT! provide money!

```
