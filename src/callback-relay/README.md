
```bash
forge create --legacy --rpc-url $REACTIVE_RPC --private-key $SEPOLIA_PRIVATE_KEY src/callback-relay/CallbackRelay.sol:CallbackRelay --value 0.1ether --constructor-args 0x04463f7c1651e6b9774d7f85c85bb94654e3c46ca79b0c16fb16d4183307b687 5 150000

export CALLBACK_RELAY_ADDR=0xa803946F334D6A34DbED19A5f91C75dA0B8C83Ba
```

OR

```bash
forge create --legacy --rpc-url $REACTIVE_RPC --private-key $SEPOLIA_PRIVATE_KEY src/callback-relay/TickCallbackRelay.sol:TickCallbackRelay --value 0.1ether --constructor-args 0x04463f7c1651e6b9774d7f85c85bb94654e3c46ca79b0c16fb16d4183307b687 2 150000

export CALLBACK_RELAY_ADDR=0x8F3e7dD5E1324daE0dE11d37B66Ef548ce7Ac080
```
