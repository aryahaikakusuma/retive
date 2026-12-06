# V2 preflight and first-stage dry run

Status update: the operator has signed stage 1; **Base V2 lending/token are deployed and RPC-verified**. Stage 2 Lasna Reactive is also deployed and RPC-verified, with an active subscription. Stage 3 Base callback/vault is also deployed and RPC-verified. Stage 4 Lasna callback wiring is broadcast and RPC-verified. Stage 5 Base vault wiring is broadcast and RPC-verified. Stage 6 position/reserve preparation is broadcast and verified, including two cross-chain callbacks correctly skipped while Off. Stage 7 enabling TopUp is broadcast and verified. Stage 8 trigger and its full TopUp recovery are broadcast and verified: three capped spends reached HF ≥2.00, followed by a Healthy skip. See [V2 recovery proof](V2-RECOVERY-PROOF.md). See [V2 staged deployment evidence](V2-DEPLOYMENT-PROOFS.md) for verified addresses, actual fees, and the next gate. No V2 transaction was signed or broadcast by the agent; the operator-signed trigger's TopUp recovery loop is verified. The checks and first-stage signing instructions below are historical; **do not rerun stage 1**.

## Public configuration and RPC checks

Operator: `0x9fBd7E89deCa5480619518f7cAd793E5c6FAbb53`.

Only allowlisted public `.env` fields were reported. `DEPLOYER_ADDRESS` matches the operator. All `V2_*` address/funding fields are absent; the agent did not change `.env`, access a keystore, or request a password/private key.

| Network | Verified chain ID | Snapshot block | Operator native balance | Operator nonce | RPC gas-price sample |
| --- | --- | --- | --- | --- | --- |
| Base Sepolia | 84532 | 62513828 | 0.011686046159864945 ETH | 7 | 6,000,000 wei |
| Reactive Lasna | 5318007 | 9043909 | 0.823084299999180843 lREACT | 2 | 100,000,000,000 wei |

These are point-in-time reads, not continuing balance guarantees. Planned Base allocations are 0.001 ETH collateral + 0.0006 ETH top-up reserve + 0.001 ETH callback execution funding = 0.0026 ETH, excluding deployment/transaction fees. Planned Reactive funding is 0.25 lREACT, excluding deployment/setup fees. Current balances exceed those allocations; remaining stage estimates still need to be obtained.

## Completed simulation

Run from `contracts/`, without wallet flags or `--broadcast`:

```powershell
& "$env:USERPROFILE\.foundry\bin\forge.exe" script script/DeployV2.s.sol:DeployV2 --sig "deployBase()" --rpc-url https://sepolia.base.org --sender 0x9fBd7E89deCa5480619518f7cAd793E5c6FAbb53 --fork-block-number 62513828
```

Observed output, exit 0:

```text
Script ran successfully.
Chain 84532
Estimated gas price: 0.011 gwei
Estimated total gas used for script: 1607829
Estimated amount required: 0.000017686119 ETH
SIMULATION COMPLETE.
```

Forge's fee estimate differs from the earlier RPC gas-price sample and is not a guaranteed fee. This stage creates the isolated V2 lending contract and its mock token, not the Reactive or callback contracts. Forge may write ignored dry-run/cache artifacts; those are not receipts or deployed addresses. No simulated address was copied into `.env` or the frontend.

## Next gate: operator-signed Base deployment

Only after explicit operator approval, run locally from `contracts/` and unlock the existing encrypted account privately:

```powershell
& "$env:USERPROFILE\.foundry\bin\forge.exe" script script/DeployV2.s.sol:DeployV2 --sig "deployBase()" --rpc-url https://sepolia.base.org --account retive-testnet --broadcast
```

Do not paste the password or private key into chat. Before signing, confirm the account resolves to the operator address above and the RPC is Base Sepolia. This command uses current chain state; the earlier fork block is intentionally omitted. A new simulation failure is a stop condition, not a reason to skip simulation.

After signing, inspect the successful actual transaction receipt, creation address, bytecode, owner, and `token()` getter. Only then save verified `V2_LENDING_ADDRESS` and `V2_TOKEN_ADDRESS` alongside the unchanged V1 fields. Public transaction hashes and contract addresses can be shared for verification.

Next, simulate `deployReactive()` on Lasna using the verified V2 lending address and agreed public funding amount. Follow the remaining stages in [V2-TOP-UP.md](V2-TOP-UP.md), simulating and verifying each stage before proceeding. Do not run later stages with invented, dry-run, or V1 addresses.
