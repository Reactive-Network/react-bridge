# REACTIVE BRIDGE

## Testing Setup Instructions

Deploy the WREACT token from the `wreact-erc20-token` repo to Sepolia:

```
forge create --rpc-url $SEPOLIA_RPC --private-key $SEPOLIA_PRIVATE_KEY src/WrappedReact.sol:WrappedReact
```

Deployed:

```
export WREACT_ADDR=0xA0B5cDa7347c71F37131d84b3dBbFE5539D3FB44
```

Deploy the non-reactive bridge component to Sepolia:

```
forge create --rpc-url $SEPOLIA_RPC --private-key $SEPOLIA_PRIVATE_KEY src/Bridge.sol:Bridge --value 0.1ether --constructor-args $SEPOLIA_CALLBACK_PROXY_ADDR 2 false 10 $WREACT_ADDR true 0.05ether 250
```

Deployed:

```
export BRIDGE_ADDR=... # To be specified later
```

If the token is mintable, authorize the bridge to mint WREACT:

```
cast send --rpc-url $SEPOLIA_RPC --private-key $SEPOLIA_PRIVATE_KEY $WREACT_ADDR "authorizeMinter(address)" $BRIDGE_ADDR
```

Otherwise, provide liquidity to the bridge directly:

```
cast send --rpc-url $SEPOLIA_RPC --private-key $SEPOLIA_PRIVATE_KEY $WREACT_ADDR "transfer(address,uint256)" $BRIDGE_ADDR 1ether
```

Deploy the reactive bridge component (deployment keys must match):

```
forge create --rpc-url $REACTIVE_RPC --private-key $SEPOLIA_PRIVATE_KEY src/ReactiveBridge.sol:ReactiveBridge --value 1ether --constructor-args 11155111 $BRIDGE_ADDR 2 false 10 0.05ether 250
```

Deployed:

```
export RBRIDGE_ADDR=... # To be specified later
```

To bridge REACT to Sepolia:

```
cast send --rpc-url $REACTIVE_RPC --private-key $SEPOLIA_PRIVATE_KEY $RBRIDGE_ADDR "bridge(uint256,address)" 0x123467 0xAfEfa3FeC75598E868b8527231Db8c431E51c2AE --value 1ether
```

This should result in four reactive transactions on the bridge contract:

1. The first one reacting to the `SendMessage` event from the RN, and sending the initial message callback to Sepolia.
2. The second one reading to the `ConfirmationRequest` event from Sepolia, and sending back the first confirmation callback.
3. The third one reacting to another `ConfirmationRequest`, and sending the final confirmation callback, resulting in the minting of WREACT tokens on Sepolia.
4. The fourth one reacting to `DeliveryConfirmation` event from the other side of the bridge and producing no callbacks.

To unwrap some WREACT and send it back to RN, first authorize the Sepolia part of the bridge:

```
cast send --rpc-url $SEPOLIA_RPC --private-key $SEPOLIA_PRIVATE_KEY $WREACT_ADDR "approve(address,uint256)" $BRIDGE_ADDR 0.75ether
```

Now initiate the bridging sequence:

```
cast send --rpc-url $SEPOLIA_RPC --private-key $SEPOLIA_PRIVATE_KEY $BRIDGE_ADDR "bridge(uint256,address,uint256)" 0x987643 0xAfEfa3FeC75598E868b8527231Db8c431E51c2AE 0.75ether
```

This will also result in four reactive transactions with similar semantics:

1. `InitialMessage` from Sepolia bridge.
2. First `Confirmation`.
3. Final confirmation resulting in a callback to RN, which performs the actual transfer of funds.
4. `Delivered` from RN, causing the a callback to Sepolia confirming final delivery.
