# Deployment checklist

- Compile with solc 0.8.20 or newer and confirm there are no warnings.
- Choose the owner set before deployment; owner addresses cannot be edited in the constructor after broadcast.
- Set the threshold to a value greater than zero and no greater than the owner count.
- Verify the deployed bytecode matches the local build artifact.
- Fund the wallet with a small deposit and confirm the Deposit event.
- Submit a no-value call to a known view target and confirm the Submission event.
- Confirm the transaction from enough owners to meet the threshold.
- Execute the transaction and check the Execution event.
- Test an administrative self-call on a staging deployment before production use.
- Record the deployed address, solc version, and constructor arguments in the release notes.

## Operational notes

- Keep at least one backup owner outside the primary signing group.
- Review calldata before confirming; the wallet forwards it without decoding.
- Treat owner and threshold changes as high-risk multisig transactions.
- Recheck the threshold after removing an owner.
