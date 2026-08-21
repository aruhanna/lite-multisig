# lite-multisig

A compact M-of-N multisig for EVM chains. Owners submit, confirm, and execute transfers; execution requires the configured threshold and is recorded on-chain.

Compile and inspect the ABI with:

```sh
solc --bin --abi contracts/LiteMultisig.sol
```

The contract is self-contained and targets solc 0.8.20 or newer. Companion notes cover storage layout and deployment checks.
