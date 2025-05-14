# Current PRQ Bridge Deployment

This setup deploys two `Bridge` contracts and two `ReactiveBridge` contracts for bridging PRQ and REACT between Ethereum Sepolia and Reactive Kopli.

## Environment Variables

Before proceeding further, configure these environment variables:

* `SEPOLIA_RPC` — RPC URL for the destination chain, (see [Chainlist](https://chainlist.org)).
* `SEPOLIA_PRIVATE_KEY` — Private key for signing transactions on the destination chain.
* `REACTIVE_RPC` — RPC URL for the Reactive Network (see [Reactive Docs](https://dev.reactive.network/reactive-mainnet)).
* `REACTIVE_PRIVATE_KEY` — Private key for signing transactions on the Reactive Network.
* `SEPOLIA_CALLBACK_PROXY_ADDR` — The service address on the destination chain (see [Reactive Docs](https://dev.reactive.network/origins-and-destinations#callback-proxy-address)).

> ⚠️ **Broadcast Error**  
> If you see the following message: `error: unexpected argument '--broadcast' found`, it means your Foundry version (or local setup) does not support the `--broadcast` flag for `forge create`. Simply remove `--broadcast` from your command and re-run it.

## Step 1 — Set Token Addresses

Export the existing PRQ token addresses deployed on Ethereum Sepolia:

```bash
export PRQ_ETH_ADDR=0xd20912f294Aa6a6ca56a3d8481202f6881c27c88
export PRQ_BSC_ADDR=0xf981E3a90Cddb0b02C285Ebf1444d91B7Da7e883
```

## Step 2 — Deploy PRQ ETH to REACT Bridge

Export the existing address:

```bash
export PRQ_ETH_BRIDGE_ADDR=0xAeF3ed02265667f64454E5Db45a52554ebB58C90
```

```bash
forge create --broadcast --rpc-url $SEPOLIA_RPC --private-key $SEPOLIA_PRIVATE_KEY src/Bridge.sol:Bridge --value 0.1ether --constructor-args $SEPOLIA_CALLBACK_PROXY_ADDR 2 false 10 $PRQ_ETH_ADDR false false 0.05ether 250 720000
```

- `SEPOLIA_CALLBACK_PROXY_ADDR` — Callback address on Ethereum Sepolia
- `2` — Confirmations required
- `false` — No cancellations allowed
- `10` — Cancellation threshold (unused if cancellations are disabled)
- `PRQ_ETH_ADDR` — the PRQ ETH token address from Step 1
- `false` — Token is not mintable
- `false` — The bridge will NOT use the `burn()` method to reduce token supply on Ethereum Sepolia.
- `0.05ether` — Fixed fee
- `250` — Percentage fee in basis points
- `720000` —  Gas fee

## Step 3 — Deploy PRQ ETH Reactive Bridge 

Export the existing address:

```bash
export PRQ_ETH_RBRIDGE_ADDR=0xF37652D7aF808287DEB26dDcb400352d8BA012Ef
```

```bash
forge create --broadcast --legacy --rpc-url $REACTIVE_RPC --private-key $REACTIVE_PRIVATE_KEY src/ReactiveBridge.sol:ReactiveBridge --value 10ether --constructor-args 5318008 11155111 $PRQ_ETH_BRIDGE_ADDR 2 false 10 0.05ether 250 true
```

- `5318008` — Reactive Kopli chain ID
- `11155111` — Ethereum Sepolia chain ID
- `PRQ_ETH_BRIDGE_ADDR` — the PRQ Eth bridge address from Step 2
- `2` — Confirmations required
- `false` — No cancellations allowed
- `10` — Cancellation threshold (unused if cancellations are disabled)
- `0.05ether` — Fixed fee in native REACT
- `250` — Percentage fee in basis points
- `true` — Bridging from Reactive to Sepolia allowed

## Step 4 — Deploy PRQ BSC to REACT Bridge

Export the existing address:

```bash
export PRQ_BSC_BRIDGE_ADDR=0xDcE44f8794Ee6563e0B23FD9507ef21d9653c7BF
```

```bash
forge create --broadcast --rpc-url $SEPOLIA_RPC --private-key $SEPOLIA_PRIVATE_KEY src/Bridge.sol:Bridge --value 0.1ether --constructor-args $SEPOLIA_CALLBACK_PROXY_ADDR 2 false 10 $PRQ_BSC_ADDR true true 0.05ether 250 720000
```

- `SEPOLIA_CALLBACK_PROXY_ADDR` — Callback address on Ethereum Sepolia
- `2` — Confirmations required
- `false` — No cancellations allowed
- `10` — Cancellation threshold (unused if cancellations are disabled)
- `PRQ_BSC_ADDR` — The PRQ BSC token address from Step 1
- `true` — Token is mintable
- `true` — The bridge will use the `burn()` method to reduce token supply on Ethereum Sepolia.
- `0.05ether` — Fixed fee
- `250` — Percentage fee in basis points
- `720000` — Gas Fee

## Step 5 — Deploy PRQ BSC Reactive Bridge

Export the existing address:

```bash
export PRQ_BSC_RBRIDGE_ADDR=0xe8B67954A82ED77B9E78baEcd37f0CEcc88CbA4C
```

```bash
forge create --broadcast --legacy --rpc-url $REACTIVE_RPC --private-key $REACTIVE_PRIVATE_KEY src/ReactiveBridge.sol:ReactiveBridge --value 10ether --constructor-args 5318008 11155111 $PRQ_BSC_BRIDGE_ADDR 2 false 10 0.05ether 250 false
```

- `5318008` — Reactive Kopli chain ID
- `11155111` — Ethereum Sepolia chain ID
- `PRQ_BSC_BRIDGE_ADDR` — the PRQ BSC bridge address from Step 4
- `2` — Confirmations required
- `false` — No cancellations allowed
- `10` — Cancellation threshold (unused if cancellations are disabled)
- `0.05ether` — Fixed fee in native REACT
- `250` — Percentage fee in basis points
- `false` — Bridging from Reactive to Sepolia NOT allowed
