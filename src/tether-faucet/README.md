# Tether Faucet

## Overview

Tether Faucet enables rate-limited, cross-chain exchange between REACT and USDT tokens using a two-contract system:

- `Faucet`: An EVM-side minting faucet (e.g., Ethereum Sepolia) that enforces usage caps per address and per epoch.
- `ReactiveFaucet`: A Reactive Network contract that bridges REACT to USDT based on a dynamic exchange rate, maintained by authorized feeds.

This system enables testnet bridging of REACT to ERC-20 tokens like USDT, with real-time oracle-controlled pricing and built-in anti-abuse mechanisms.

## Contracts

`Faucet` inherits from a `Bridge` base contract and mints USDT (or another ERC-20) on the EVM side in response to valid bridge messages. It applies configurable limits per address and per epoch to prevent abuse. The owner can update these limits at any time.

`ReactiveFaucet` resides on the Reactive Network and sends bridge messages to the `Faucet` contract. It calculates the corresponding USDT amount using a dynamic exchange rate that can be modified on-chain by whitelisted feed addresses. This setup allows decentralized control over conversion rates.

## Further Considerations

The system demonstrates essential bridging features but could be expanded with:

- **Multi-Token Support**: Allowing swaps from REACT to various ERC-20 tokens via a shared faucet interface.
- **Feed Redundancy & Aggregation**: Supporting multiple oracles and deriving rates via median or consensus.
- **Usage Analytics**: Exposing real-time data on faucet consumption, quotas, and epoch metrics.
- **Decay/Cooldown Mechanics**: Introducing gradual replenishment of usage limits.
- **Advanced Access Controls**: Adding pauser/emergency roles beyond the default owner/feed setup.

## Deployment & Testing

### Environment Variables

Before proceeding further, configure these environment variables:

* `SEPOLIA_RPC` — RPC URL for the destination chain, (see [Chainlist](https://chainlist.org)).
* `SEPOLIA_PRIVATE_KEY` — Private key for signing transactions on the destination chain.
* `REACTIVE_RPC` — RPC URL for the Reactive Network (see [Reactive Docs](https://dev.reactive.network/reactive-mainnet)).
* `REACTIVE_PRIVATE_KEY` — Private key for signing transactions on the Reactive Network.
* `SEPOLIA_CALLBACK_PROXY_ADDR` — The service address on the destination chain (see [Reactive Docs](https://dev.reactive.network/origins-and-destinations#callback-proxy-address)).
* `CLIENT_WALLET` — Deployer's EOA wallet address

> ⚠️ **Broadcast Error**  
> If you see the following message: `error: unexpected argument '--broadcast' found`, it means your Foundry version (or local setup) does not support the `--broadcast` flag for `forge create`. Simply remove `--broadcast` from your command and re-run it.

### Step 1 — WREACT Token

Deploy the `WREACT` contract from the [wreact-erc20-token](https://github.com/Reactive-Network/wreact-erc20-token) repository to the relevant destination chain (Ethereum Sepolia in our case):

```bash
forge create --broadcast --rpc-url $SEPOLIA_RPC --private-key $SEPOLIA_PRIVATE_KEY src/WrappedReact.sol:WrappedReact
````

Assign its address to `USDT_ADDR` just for the sake of this demo as technically they're both ERC-20 tokens.

### Step 2 — USDT Token

Export the given USDT address if needed:

```bash
export USDT_ADDR=0x3e8a9aE382CB5ac7856Ba8d84E116F16919BF68C
```

If deployed own token in the first step, invoke the `authorizeMinter()` and `mint()` methods:

```bash
cast send --rpc-url $SEPOLIA_RPC --private-key $SEPOLIA_PRIVATE_KEY $USDT_ADDR "authorizeMinter(address)" $CLIENT_WALLET
```

```bash
cast send --rpc-url $SEPOLIA_RPC --private-key $SEPOLIA_PRIVATE_KEY $USDT_ADDR "mint(address,uint256)" $CLIENT_WALLET 100ether
```

### Step 3 — Deploy Faucet

Export the existing `Faucet` address if needed:

```bash
export FCT_ADDR=0xA19213b237BA45EbEFc0bee58a850236A828F92c
```

Or deploy with the following constructor args:

- `SEPOLIA_CALLBACK_PROXY_ADDR` — Callback proxy address
- `USDT_ADDR` — Mintable ERC-20 token
- `10000` — Gas fee
- `100` — Epoch duration (in blocks)
- `2` — Max amount per epoch
- `1.5` — Max amount per address

```bash
forge create --broadcast --rpc-url $SEPOLIA_RPC --private-key $SEPOLIA_PRIVATE_KEY src/tether-faucet/Faucet.sol:Faucet --value 0.2ether --constructor-args $SEPOLIA_CALLBACK_PROXY_ADDR $USDT_ADDR 10000 100 2ether 1.5ether
```

### Step 4 — Deploy ReactiveFaucet

Export the existing `ReactiveFaucet` address if needed:

```bash
export RFCT_ADDR=0xe8B67954A82ED77B9E78baEcd37f0CEcc88CbA4C
```

Or deploy with the following constructor args:

- `5318008` — Reactive Kopli chain ID;
- `11155111` — Ethereum Sepolia chain ID;
- `FCT_ADDR` — Faucet address.
- `100` — Exchange rate scaled by 1000, meaning 1 USDT will be converted to 0.1 REACT.
- `[$CLIENT_WALLET]` — Feed list authorized to update the rate

```bash
forge create --legacy --broadcast --rpc-url $REACTIVE_RPC --private-key $REACTIVE_PRIVATE_KEY src/tether-faucet/ReactiveFaucet.sol:ReactiveFaucet --value 1ether --constructor-args 5318008 11155111 $FCT_ADDR 100 [$CLIENT_WALLET]
```

### Step 5 — Approve Faucet to Spend USDT

Grant the faucet permission to spend USDT on behalf of the client wallet:

```bash
cast send --rpc-url $SEPOLIA_RPC --private-key $SEPOLIA_PRIVATE_KEY $USDT_ADDR "approve(address,uint256)" $FCT_ADDR 10ether
```

Try exceeding the faucet's per-address limit (should revert):

```bash
cast send --rpc-url $SEPOLIA_RPC --private-key $SEPOLIA_PRIVATE_KEY $FCT_ADDR "bridge(uint256,address,uint256)" 76438776 $CLIENT_WALLET 3ether --value 0.2ether
```

- `76438776` — a unique message ID (must be different each time)
- `CLIENT_WALLET` — wallet address
- `3ether` — the requested amount of USDT
- `--value 0.2ether` — gas fee

**Expected**: Revert with `"Address amount exceeded"`

### Step 7 — Valid Exchange

Send a valid bridge message within limits:

```bash
cast send --rpc-url $SEPOLIA_RPC --private-key $SEPOLIA_PRIVATE_KEY $FCT_ADDR "bridge(uint256,address,uint256)" 327676532 $CLIENT_WALLET 1.5ether --value 0.2ether
```

- `327676532` — a unique message ID (must be different each time)
- `CLIENT_WALLET` — wallet address
- `1.5ether` — the requested amount of USDT
- `--value 0.2ether` — gas fee

**Expected**: Transaction success
