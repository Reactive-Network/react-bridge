Current devnet deployment:

```bash
export PRQ_ETH_ADDR=0xd20912f294Aa6a6ca56a3d8481202f6881c27c88
export PRQ_BSC_ADDR=0xf981E3a90Cddb0b02C285Ebf1444d91B7Da7e883

forge create --rpc-url $SEPOLIA_RPC --private-key $SEPOLIA_PRIVATE_KEY src/Bridge.sol:Bridge --value 0.1ether --constructor-args $SEPOLIA_CALLBACK_PROXY_ADDR 2 false 10 $PRQ_ETH_ADDR false false 0.05ether 250

export PRQ_ETH_BRIDGE_ADDR=0xAeF3ed02265667f64454E5Db45a52554ebB58C90

forge create --legacy --rpc-url $REACTIVE_RPC_DEVNET --private-key $SEPOLIA_PRIVATE_KEY src/ReactiveBridge.sol:ReactiveBridge --value 10ether --constructor-args 5318008 11155111 $PRQ_ETH_BRIDGE_ADDR 2 false 10 0.05ether 250 true

export PRQ_ETH_RBRIDGE_ADDR=0xF37652D7aF808287DEB26dDcb400352d8BA012Ef

forge create --rpc-url $SEPOLIA_RPC --private-key $SEPOLIA_PRIVATE_KEY src/Bridge.sol:Bridge --value 0.1ether --constructor-args $SEPOLIA_CALLBACK_PROXY_ADDR 2 false 10 $PRQ_BSC_ADDR true true 0.05ether 250

export PRQ_BSC_BRIDGE_ADDR=0xDcE44f8794Ee6563e0B23FD9507ef21d9653c7BF

forge create --legacy --rpc-url $REACTIVE_RPC_DEVNET --private-key $SEPOLIA_PRIVATE_KEY src/ReactiveBridge.sol:ReactiveBridge --value 10ether --constructor-args 5318008 11155111 $PRQ_BSC_BRIDGE_ADDR 2 false 10 0.05ether 250 false

export PRQ_BSC_RBRIDGE_ADDR=0xe8B67954A82ED77B9E78baEcd37f0CEcc88CbA4C
```
