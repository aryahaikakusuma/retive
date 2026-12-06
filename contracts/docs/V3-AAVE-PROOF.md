# V3 Aave — admission and recovery hardening proof

## Scope and evidence boundary

Phase 1 is **operator-onboarded**, with **at most 10 active policies** and a **shared gas budget**. Repay and TopUp on the same position occupy two policies. Only Base Sepolia (84532), Lasna (5318007), the fixed Aave pool, WETH collateral and USDC variable debt are supported.

**Not deployed. No transactions were broadcast.** All execution evidence below is local or fork simulation, not autonomous live delivery. V1/V2 and the 25 original contract-workspace files (including `.env`) remain byte-identical. No frontend files were read, built or modified.

This document records the hardening pass. [V3-PHASE1-PROOF.md](V3-PHASE1-PROOF.md) retains the full market, custody, transport and historical deployment-rehearsal context. Its historical rehearsal addresses and deployment gas estimates predate this revision and must not be used as live configuration or current estimates.

## Registration and onboarding

`RetivePolicyV3.register()` enforces all of the following:

- The registry owner has approved the calling **position address** using `setPositionApproved(position, true)`. Only the registry owner can approve/revoke; zero addresses are rejected. Approval applies to both action choices, not to the externally signing address of a smart account.
- The caller has a **positive recorded balance in the selected action reserve**: USDC for Repay or WETH for TopUp. This is permanent and applies to initial registration, updates and re-registration. Other users' reserves, the other asset and native gas funds do not qualify. There is no bypass toggle.
- The fixed pool is currently allowed and the position has qualifying WETH collateral and USDC variable debt; E-mode remains unsupported.
- `threshold > 1e18`, `threshold < target <= 10e18`, positive cap and `cap >= spent`. Above-limit targets revert; inputs are not silently rewritten.
- Activating a new/inactive policy cannot exceed the shared `V3Market.MAX_POLICIES = 10` bound. Registry and subscriber use that one source.

Future onboarding order, only after separately approved deployments: wire both chains; approve the position; have the position fund its selected reserve; have that same position register; verify status propagation; monitor native fee funding separately. No approvals, live registration or funding were sent during this pass.

**Revocation is admission-only**, as requested: `setPositionApproved(position, false)` blocks subsequent registrations/updates. It does not cancel existing policies, stop subscriber dispatch, reclaim a slot or seize funds. The position holder still exclusively clears policies and withdraws unspent reserves. The subscriber does not read the approval list.

Approval and one-time positive funding are not ongoing gas guarantees. An approved position may later withdraw its reserve or close its debt while its policy stays active. The operator must onboard trusted positions and coordinate clears; pool revocation also stops spending rather than callback dispatch. Skips still consume the shared gas budget.

## Bounded tracking recovery

The subscriber has 10 tracked slots and 10 pending slots, allocated once from the shared bound. A valid new `PolicyStatus(true)` arriving when tracked slots are full is retained in pending and emits `PolicyQueued(key, revision)`, replacing the old drop-on-full behavior.

- A tracked clear removes its key and automatically promotes one pending key into the free slot in at most 10 iterations. Repeated clears drain the pending set without needing registration redelivery.
- Newer status revisions update an existing pending entry without duplicating it. A pending clear removes that entry. Stale/duplicate revisions cannot resurrect or duplicate a policy.
- Only tracked slots receive feed callbacks: at most 10 per reaction, regardless of pending occupancy.
- If both bounded sets are full, an additional active status explicitly reverts with `Pending policy limit`; the revision is not advanced and no existing key is evicted. This is observable failure, not silent loss. The same revision can be accepted after capacity becomes available.

A finite buffer cannot promise recovery from arbitrary missing clears or unlimited reordering. **Network retry of a reverted reaction is not established.** Monitor queued/tracked events and failed reactions; if delivery was lost, coordinate a fresh owner-approved, funded registration revision. No unattended reconciliation or unbounded queue was added.

## Target and arithmetic bounds

`_needed()` receives `min(cap - spent, reserveBalance)` before calculating the action amount. Repay additionally bounds by actual variable debt. `V3Math.upTo()` compares full-width products before division/round-up so a requested quotient cannot overflow before the spending bound is applied. TopUp propagates its limit backwards through value and liquidation-threshold conversion stages.

Regressions establish:

- Registration rejects both `10e18 + 1` and `uint256.max` targets.
- The maximum permitted target (`10e18`) with a tiny `1e12` WETH-unit cap executes exactly at that cap, resets allowance and subsequently skips with `CapExhausted`.
- Increasing a lifetime cap uses only its unspent remainder; prior spending cannot reset.
- A test-only `_needed()` harness handles the previously overflowing `uint256.max` target with a tiny budget. That raw target cannot enter a registered production policy.
- Fuzzed capped arithmetic matches a representable reference; fuzzed TopUp quotes match the existing rounded target calculation bounded by the cap.

## Test output

Run from `contracts/`, with process-local environment variables only:

```powershell
$env:V3_RUN_FORK = 'true'
forge test -vv
forge fmt --check
forge build --sizes
```

Observed after this hardening:

```text
RetiveTest:       21 passed; 0 failed; 0 skipped
RetiveV2Test:     25 passed; 0 failed; 0 skipped
RecoveryV2Test:   16 passed; 0 failed; 0 skipped
RetiveV3Test:     46 passed; 0 failed; 0 skipped
RetiveV3ForkTest:  4 passed; 0 failed; 0 skipped
Total:          112 passed; 0 failed; 0 skipped
forge fmt --check: exit 0
forge build --sizes: exit 0
```

There are 17 added local regressions, with four V3 fuzz tests running 256 cases each. Coverage includes owner-only/revocable admission, asset-specific permanent funding checks, full-then-clear recovery using actual registry policies, pending duplicate/stale/clear behavior, explicit pending overflow and retry after capacity returns, maximum-target execution, remaining-budget arithmetic and shared-bound equality.

Build succeeds with non-blocking lint/style notices, including existing V1/V2 warnings; this is not a warning-free audit claim. Runtime sizes: Policy **6,220 B**, Callback **6,550 B**, Reactive **4,723 B**, each Reserve **3,284 B**.

## Fork results and remaining live evidence

Pinned forks: Base **66997648**, Lasna **9872838**. Feed remains resolved through AaveOracle, never hardcoded into the deployment path. Heartbeat and deviation threshold remain unknown.

| Path | Direct target-call gas | Spent in native action units | Health afterward |
| --- | ---: | ---: | ---: |
| Repay | 403,972 | 119243345 USDC | 2000000000163930807 |
| TopUp | 395,426 | 176040671734876085 WETH | 2000000000007534709 |
| Healthy skip | 140,381 | 0 | Unchanged |

All three fit the unchanged **800,000** target-call gas limit. Allowances reset to zero and the other asset's reserve is preserved. Both simulated fee-debt reads are zero after each run.

These are direct target-call measurements, not complete proxy transactions, fully cold worst-case estimates or Base L1 fees. A later separately approved live run still needs origin/reaction/callback receipts, actual delivery costs including Base `l1Fee`, and both Base and Lasna fee debts checked. A live `ProtectionSkipped(Healthy)` receipt remains sufficient phase-1 transport evidence. No deployment was performed in this hardening pass.
