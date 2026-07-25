# Gas and storage notes

The contract keeps one dynamic owner array and two mappings. Confirmation state is stored per transaction and per owner, so each confirmation writes one boolean slot and updates the packed transaction counter.

## Storage layout

| Slot group | Value | Notes |
| --- | --- | --- |
| 0 | `_owners` | Dynamic address array; length and elements share the array slot. |
| 1 | `_isOwner` | Mapping from owner address to membership flag. |
| 2 | `_threshold` | Confirmation count required for execution. |
| 3 | `_transactionCount` | Monotonic id source for submissions. |
| 4 | `_transactions` | Mapping from id to transaction record. |
| 5 | `_confirmations` | Nested mapping for per-owner confirmation flags. |

## Execution ordering

The execute path marks the transaction as executed before forwarding the call. A failed target call reverts the whole frame, including the executed flag, so retry remains possible after a failure.

## View helpers

`getTransactionIds(cursor, limit)` returns a bounded page of ids. This keeps read-only integrations from scanning the full transaction history in one call. The page size is capped by the remaining transaction count.

## Administrative calls

`addOwner`, `removeOwner`, and `changeThreshold` are restricted to self-calls. Use a normal multisig submission whose target is the wallet address and whose calldata is the encoded administrative function.

## Compile check

Run `solc --bin --abi contracts/LiteMultisig.sol` against solc 0.8.20 or newer. The source has no imports and does not depend on a framework.
