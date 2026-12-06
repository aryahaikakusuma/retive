# V2 capped recovery to 2.00

Status: **V2 TopUp recovery live-verified**. The $1,625 trigger produced three capped ETH top-ups, restoring HF from 1.30 to at least 2.00 with unchanged 1 rUSD debt and untouched 0.5 rUSD reserve, followed by a Healthy skip. See [live recovery proof](V2-RECOVERY-PROOF.md) and [machine-readable evidence](v2-top-up-proof.json). Separate V2 Repay proof remains deferred. See [V2 deployment evidence](V2-DEPLOYMENT-PROOFS.md). V1 source, script, addresses, and [historical repayment proof](TRANSACTION-PROOFS.md) remain separate. V1 still triggers strictly below 1.30 and does not implement this recovery target.

## Trigger, target, and custody

V2 begins a recovery cycle when the Base callback observes health **at or below 1.30**. An active cycle continues above 1.30 until a callback observes health **at least 2.00**, the selected reserve empties, or the user changes the action. Starting health of 1.60 does not itself authorize spending.

| Funds | Custody | Purpose / per-callback cap |
| --- | --- | --- |
| rUSD repayment reserve | `RetiveCallbackV2` | Repay up to 0.25 rUSD |
| ETH protection reserve | `CollateralReserve`, created by the callback | Add up to 0.00025 ETH collateral for the protected user |
| Base execution ETH | Callback / proxy fee accounting | Callback gas only |
| lREACT | Reactive contract / system fee accounting | Reaction gas only |

`setAction` is protected-user-only: `0 = Off`, `1 = Repay`, `2 = TopUp`. Deployment defaults to Off. One action per cycle; no automatic fallback or simultaneous second action. Each spending callback uses the least of its cap, available selected reserve, and amount required for the current position to reach 2.00. Top-up leaves debt unchanged. Repayment leaves collateral unchanged.

Top-up rounds the required collateral upward to a whole wei, inverting both flooring stages of the lending health calculation. Repayment computes the largest remaining debt that reaches the target. The final step can be smaller than the cap. A price gap can require more callbacks; the initial trigger is not guaranteed to be observed at exactly 1.30.

The vault is necessary because inherited `AbstractPayer.pay()` and `_coverDebt()` can spend the callback's entire native balance. A callback balance counter cannot isolate collateral from fees.

Use vault `fund()` and `withdraw(amount)` for unused tracked ETH. Direct sends are rejected; forced ETH is untracked and has no rescue path. Only the callback can invoke `topUp(amount)`, always crediting `lending.depositFor(protectedUser)`. The lending entry point accepts only its owner-configured, one-time-wired vault. Deposited ETH becomes lending collateral, withdrawable through lending's health-checked withdrawal rules. Gas deposits are not user-withdrawable collateral reserves.

## Recovery lifecycle and limitations

- Base owns `recoveryActive()` and rechecks **current** health on every callback. Reactive forwards every valid subscribed user health event, including events above 1.30 and at/above 2.00 or debt-free. This supports continuation and observing external recovery without a keeper. It also means even healthy/Off/preparation events can incur reaction and callback fees.
- Authentication, event-ID deduplication, and current-health checks apply to every step. Each action change clears the cycle and records its Base block; origin events at or before that block, or from a future block, are skipped. Same-block configuration events are conservatively skipped.
- A successful spend emits another lending health event. That drives the next on-chain reaction. Final target-reaching events can cause one additional skipped callback; this is not another spend. Delivery, execution gas, and reserves are all necessary. There is no off-chain bot or scheduled retry.
- Reverted transfers revert spending, recovery state, and the processed ID, permitting a transport retry. Successful duplicate IDs never spend again.
- Reserve depletion ends recovery. Withdrawing the selected rUSD reserve to zero clears the cycle; the ETH vault records a depletion nonce, so withdrawal-to-zero followed by refill also invalidates it. Refilling does not replay requests or resume a cycle above 1.30. A fresh event whose delivery observes health at/below 1.30 can begin a new cycle.
- Health is not continuously observed. If an external deposit temporarily raises health to 2.00 and the user withdraws it before callback delivery, the callback sees the lower current health and can continue the existing cycle. Similarly, temporary debt-free states followed by reborrowing need not be observed. This is current-health-at-delivery semantics, not a guarantee to latch every transient historical crossing.
- Off disables spending, not subscriptions or fees. Caps are per callback, not per incident/day: a severe decline can consume the entire selected reserve.
- Inherited permissionless rUSD repayment still generates subscribed events. A third party holding rUSD can induce paid callbacks, now even when healthy because V2 forwards all valid health events. Vault-only `depositFor` removes the native-ETH dust route, not this mock-protocol fee-griefing surface. Production integration needs a separate fee/event policy.
- One user only; no real oracle, liquidation engine, yield, pooled lending, swap, reserve-percentage policy, or minimum-reserve lock. Manual collateral additions use lending `deposit()` from the wallet; vault-funded manual allocation is outside this milestone.

## Acceptance: 1.60 → 1.30 → 2.00

The deployment fixture funds **0.0006 ETH** in the vault. The UI Demo deliberately retains 0.0005 ETH to demonstrate exhaustion unless extra demo funds are added.

| State | Price USD | Collateral ETH | Debt rUSD | HF | Vault ETH |
| --- | --- | --- | --- | --- | --- |
| Prepared | 2,000 | 0.001 | 1 | 1.60 | 0.0006 |
| Trigger | 1,625 | 0.001 | 1 | 1.30 | 0.0006 |
| Spending callback 1 | 1,625 | 0.00125 | 1 | 1.625 | 0.00035 |
| Spending callback 2 | 1,625 | 0.0015 | 1 | 1.95 | 0.0001 |
| Spending callback 3 | 1,625 | 0.001538461538461539 | 1 | ≥2.00 | 0.000061538461538461 |

Total top-up: **538461538461539 wei**. Final step: **38461538461539 wei**. rUSD reserve stays 0.5. With only 0.0005 ETH, two steps reach 1.95 and terminate with an empty vault; no repayment fallback.

Use a fresh isolated fixture to prove Repay separately: first repay 0.25 rUSD, then 0.10 rUSD; debt becomes 0.65 rUSD, HF 2.00, token reserve 0.15 rUSD, collateral 0.001 ETH, vault untouched. Do not rerun preparation/price-drop stages against a used fixture.

## Staged deployment (operator signing required)

Run from `contracts/`. Preserve V1 `.env` fields. Append public V2 fields only as actual broadcast addresses are verified; never replace `.env` or save dry-run addresses:

```dotenv
V2_LENDING_ADDRESS=<verified new Base address>
V2_TOKEN_ADDRESS=<new lending token address>
V2_REACTIVE_ADDRESS=<verified new Lasna address>
V2_CALLBACK_ADDRESS=<verified new Base callback address>
V2_COLLATERAL_RESERVE_ADDRESS=<callback.collateralReserve()>
V2_REACTIVE_FUNDING_WEI=250000000000000000
V2_CALLBACK_FUNDING_WEI=1000000000000000
```

Use the existing public `DEPLOYER_ADDRESS`. No private key/password belongs in files or chat. Budget examples are not fee quotes: 0.001 ETH collateral + 0.0006 ETH reserve + 0.001 ETH callback gas, plus Base deployment/transaction gas; separately 0.25 lREACT plus Lasna deployment gas. Multiple callbacks, preparation events, and final skipped callbacks require more execution funding than a single-step proof. Simulate each stage before seeking broadcast approval.

| Order | Network | Script signature | Save/verify |
| --- | --- | --- | --- |
| 1 | Base Sepolia | `deployBase()` | New lending/token, different from V1 |
| 2 | Lasna | `deployReactive()` | V2 lending/user-specific subscription |
| 3 | Base Sepolia | `deployCallback()` | Callback, vault, immutable sender/user/lending/proxy; target 2.00 |
| 4 | Lasna | `wireReactive()` | Recipient equals V2 callback; setter only once |
| 5 | Base Sepolia | `wireCollateralVault()` | Owner wires lending collateralVault to callback vault once |
| 6 | Base Sepolia | `preparePosition()` | Deposit, borrow, approve, fund 0.5 rUSD, fund 0.0006 ETH; mode Off |
| 7 | Base Sepolia | `enableTopUp()` | Mode 2, inactive cycle, record configuration block |
| 8 | Base Sepolia, later block | `triggerPriceDrop()` | Price 2,000 → 1,625, health exactly 1.30 |

Simulation template (no broadcast):

```powershell
& "$env:USERPROFILE\.foundry\bin\forge.exe" script script/DeployV2.s.sol:DeployV2 --sig "deployBase()" --rpc-url https://sepolia.base.org --sender <PUBLIC_DEPLOYER_ADDRESS>
```

For Lasna use `https://lasna-rpc.rnk.dev/`. After approval, the operator replaces `--sender ...` with `--account retive-testnet --broadcast` and signs privately. Stop after partial failure and inspect receipts/calldata/nonces before retrying.

Before triggering, verify active subscription, recipient, `_CALLBACK_SENDER`, user, lending/token/vault wiring, zero fee debts, execution funding, mode, `targetHealth()`, and initial reserves/position on the appropriate chain. The Base script cannot verify Lasna health. Positive native balances do not prove active delivery. Initial preparation callbacks may still be in flight; configuration-block rejection prevents them authorizing spending after mode selection.

V1 has no owner pause/unsubscribe wrapper; an EOA cannot unsubscribe on its behalf. Keep V1 isolated rather than relying on depleted gas to disable it.

## Live proof checklist

TopUp evidence is verified in [V2-RECOVERY-PROOF.md](V2-RECOVERY-PROOF.md); exact data is in [v2-top-up-proof.json](v2-top-up-proof.json). Separate V2 Repay proof is deferred. Preserve these checks for future runs and never overwrite V1 proof.

- Successful trigger receipt and **each** Lasna reaction/Base callback receipt in the recovery chain, including any terminal skipped callback.
- Match every source transaction hash and event ID across `ProtectionRequested` and `ProtectionExecuted`/`ProtectionSkipped`.
- Three TopUp spends: 250000000000000, 250000000000000, and 38461538461539 wei; matching collateral/vault logs.
- Final collateral 1538461538461539 wei, debt 1e18 unchanged, rUSD reserve 0.5e18 unchanged, vault 61538461538461 wei, `recoveryActive()` false.
- HF 1.30 → 1.625 → 1.95 → ≥2.00; per-action caps and separate fee balances/debts.
- Same-Base-chain origin-to-final-spend timestamp difference with resolution stated; no latency guarantee. The 500,000 callback gas limit delivered all three spends and the terminal skip in this run; this is not a universal gas bound.
- Separate fresh-fixture Repay proof with two spends totaling 0.35 rUSD.

## Frontend handoff

Demo: $2,000 → $1,625, trigger ≤1.30, target 2.00, one simulated capped spend per timer step. Sample ETH reserve stops at 1.95; depositing at least 0.000039 ETH more before starting allows three spending callbacks to reach 2.00. Demo wallet limits remain 5 rUSD / 0.005 ETH. Reset restores sample funds. Scripted times are not network latency.

Live remains read-only and defaults to V1. After verifying deployments, set `V2_DEPLOYMENT` in `frontend/src/live.js` to `{ version: 2, addresses: { lending, token, reactive, callback } }`. The vault, target, and cycle state are read from V2; deployment identity isolates caches. Do not substitute V1 addresses or claim historical V1 proof demonstrates this target behavior.

Local Chromium verification passed for recovery rendering, modal submission/Cancel/Escape/focus return, repeated mounted timers, reset, route preservation, Demo → Live cancellation, and layout bounds at 320–1440px. See [frontend browser QA](../../frontend/docs/BROWSER-QA.md). Live V2 delivery is now verified in the on-chain recovery proof. Browser-wallet interactions and the frontend against deployed V2 remain unverified. Signed frontend funding/action controls, manual vault-to-collateral allocation, reserve floors, and live event indexing remain outside scope.
