# V3 phase 1 — implementation and simulation proof

Current admission/recovery hardening evidence: [V3-AAVE-PROOF.md](V3-AAVE-PROOF.md). Phase 1 is **operator-onboarded**, limited to **10 active policies**, with a **shared gas budget**. Historical deployment rehearsals below predate this hardening; their gas estimates and simulated addresses are not current deployment evidence.

## Status and evidence boundary

**Implemented and fork-verified; NOT deployed and NOT live-proven.** No transaction was broadcast, no wallet was unlocked, and `.env` was not edited. The Healthy receipt described here is a **local fork log**, not an explorer receipt. There are no live V3 transaction hashes to report.

V1/V2 remain the frozen deterministic Demo/test-market deployment. V3 coexists with them; it does not replace either. Only Base Sepolia **84532** and Lasna **5318007** are used. There is exactly one allowed origin/pool tuple: `(84532, 0x8bAB6d1b75f19e9eD9fCe8b9BD338844fF79aE27)`.

All 25 pre-existing files under the contract source/script/test/docs directories, plus contract configuration, README and env files, were SHA-256 compared against a pre-edit baseline: **unchanged**. No files under `frontend/` were read or modified. No pre-V3 README, proof, V1/V2 script, source, or test was edited; this hardening pass changes only V3 sources, tests and proof documents.

### Deliverables

| New file | Purpose |
| --- | --- |
| `src/v3/AaveV3.sol` | Fixed market addresses, narrow interfaces, token-call handling and full-precision arithmetic |
| `src/v3/RetivePolicyV3.sol` | Owner allowlist, policy registration/clear, immutable key identity and cumulative budget accounting |
| `src/v3/RetiveReserveV3.sol` | Separately deployed WETH and USDC custody, owner withdrawals, exact approvals |
| `src/v3/RetiveCallbackV3.sol` | Authenticated callback, current Aave reads, decision, bounded spend and receipts |
| `src/v3/RetiveReactiveV3.sol` | Base policy/feed subscriptions and bounded Lasna dispatch, with no Base state reads |
| `script/DeployV3.s.sol` | Two-fork rehearsal plus four independently simulated deployment/wiring stages |
| `test/V3Mocks.sol` | Local token, pool, oracle, data-provider and smart-account fixtures only |
| `test/RetiveV3.t.sol` | 46 local tests, including four 256-run fuzz tests |
| `test/RetiveV3Fork.t.sol` | Four opt-in tests against the pinned real Base/Lasna contract code |
| `docs/V3-PHASE1-PROOF.md` | Implementation, fork evidence and historical deployment handoff |
| `docs/V3-AAVE-PROOF.md` | Current operator-onboarding and hardening regression evidence |

## Market and source verification

The fork suite is pinned to **Base block 66997648** and **Lasna block 9872838**. It verifies provider → pool/oracle, 8-decimal base currency, both token decimals, both aToken/vToken pairs, and both reserve configurations against the supplied market addresses.

| Reserve | Decimals | LTV | Liquidation threshold | Liquidation bonus | Active / frozen | Variable / stable borrowing |
| --- | --- | --- | --- | --- | --- | --- |
| WETH | 18 | 83.50% | 85.00% | 3% (`10300` including principal) | true / false | enabled / disabled |
| USDC | 6 | 82.50% | 86.00% | 5% (`10500` including principal) | true / false | enabled / disabled |

`DeployV3.resolveFeed()` runs on **Base**, calls `AaveOracle.getSourceOfAsset(WETH)`, validates deployed code/8 decimals, and compares the positive latest answer with `getAssetPrice(WETH)`. The resulting address is passed to the Lasna constructor and stored immutably. Neither the contracts nor the script hardcode the feed address; there is no feed env override. Lasna cannot resolve a Base oracle by an on-chain cross-network call.

Observed source: `0x4aDC67696bA383F43DD60A9e78F2C97Fbbfc7cb1`.

| Read-only snapshot | ETH/USD answer, 8 decimals | `updatedAt` |
| --- | --- | --- |
| Pinned Base block 66997648 | `159321163647` | `1796321354` |
| Final deployment rehearsal, Base block 66999586 | `158822353453` | `1796321785` |

These readings supersede the earlier brief's price snapshot for these blocks, not its market configuration. **Heartbeat: unknown. Deviation threshold: unknown.** No update during a demo window is promised. The stored feed does not automatically follow an oracle-source migration; re-resolve before deployment/wiring and require a separately approved subscriber redeployment if it changes.

## Policy, custody and execution contract

### Identity and registration

- `Policy` has exactly the requested fields. Action `1` is Repay; `2` is TopUp. Clearing sets `active=false`, rather than changing the action or deleting accounting.
- `key = keccak256(abi.encode(84532, position, pool, WETH, USDC, action))`. Including the action prevents switching the unit of an existing cumulative `spent` value. Each action is an independent lifetime budget; no conversion/reset of old spending occurs.
- The caller of `register(pool, action, threshold, target, cap)` is the position holder. A smart account calls registration/funding itself. No `tx.origin`, signer-derived beneficiary, delegation scheme or per-user factory exists.
- The registry owner approves/revokes position addresses through `setPositionApproved(position, approved)`. `register()` requires current approval; revocation blocks registration and updates, but does not cancel existing policies, stop dispatch or seize reserves. Only the position holder clears an existing policy.
- Permanently require the caller's selected action reserve to be positive at every registration/update: USDC for Repay, WETH for TopUp. Another owner's balance, the other token and native gas funds do not qualify. There is no toggle or exemption.
- Validate `threshold > 1e18`, `target > threshold`, **`target <= 10e18`**, positive cap, and `cap >= existing spent`. Above-maximum targets revert rather than silently changing the user's request. A default 1.30/2.00 is merely a caller choice.
- Validate debt in **this pool**, WETH collateral enabled with a positive balance, and positive USDC variable debt. Wallet debt elsewhere is insufficient. E-mode is explicitly unsupported in phase 1 because it changes liquidation-threshold semantics; it is rejected at registration and rechecked before spending.
- The deployment owner must explicitly allow the fixed pool. Registration and execution both check that allowlist. An arbitrary pool cannot be added to it.
- The registry admits at most **10 active policies** (not 10 addresses; Repay and TopUp count separately). Both registry and subscriber use `V3Market.MAX_POLICIES`. Clear frees an active slot; historical `spent` and revision remain. React processes at most 10 tracked slots, not the pending set.

### Funding and withdrawal

- `V3_RESERVE_WETH` and `V3_RESERVE_USDC` are different vaults, each with per-position balances. Fund by approving the selected vault and calling `fund(amount)` **from the position address**. Funding is ERC-20 WETH/USDC, never raw ETH collateral.
- Cap, spent and vault balances are in **action-token native units**: WETH wei for TopUp, USDC 6-decimal units for Repay. They are never denominated in Aave's 8-decimal USD base currency.
- `withdraw(amount)` can return only the caller's unspent recorded balance. Successful spending reduces that balance and monotonically increases policy `spent`; clearing does not make spent assets withdrawable.
- Native ETH in the callback and lREACT in the subscriber are fee funds, separate from protection custody. Direct token donations are not credited to a user's reserve; use `fund`, not a direct transfer. No rescue/withdraw-on-behalf-of-Aave functionality was added.

### Trigger and transport

1. Deploy and wire the subscriber **before registration**. It subscribes to Base `PolicyStatus(bytes32,bool,uint256)` logs and the resolved feed's `AnswerUpdated(int256,uint256,uint256)` logs.
2. Policy status events populate/remove the bounded list. Per-key revisions reject stale/duplicate status updates. A new active key arriving when all tracked slots are full enters a **10-key pending set** with `PolicyQueued`; the next tracked clear automatically promotes a pending key. Pending clears remove their key, and duplicates do not consume more slots. If both sets are full, the reaction explicitly reverts `Pending policy limit` without advancing the revision: it is not silently dropped. Delivery/retry beyond this finite reorder buffer is not guaranteed.
3. A valid AnswerUpdated event requests a separate 800,000-gas callback for each tracked key. Fees scale **linearly with policies per reaction**, including callbacks that ultimately skip. There is no batch callback or scheduler.
4. Origin dedupe is exactly `keccak256(abi.encode(uint256(84532), feed, blockHash, txHash, logIndex))`. **5318007 is not used in that hash.** Callback replay protection is `(eventId, policyKey)`, so one feed event can reach multiple policies but not spend twice on one.
5. Payload: `protect(address reactiveSender, bytes32 eventId, bytes32 key, uint256 originBlock, uint256 updatedAt)`. The transport placeholder sender is replaced/authenticated by the proxy. **No health factor or proposed spending amount is transported.**
6. Stale rounds still dispatch. The source `updatedAt` is preserved in request, skipped and executed events; only fresh Base account reads decide whether spending is allowed.

### Base decision

- Both the exact Base callback proxy and the configured Reactive sender must authenticate.
- Reject unallowlisted/foreign pools **before even reading them**.
- Read `getUserAccountData(position)` on Aave, then re-read the policy and check `active` **after the health read**. An in-flight callback cannot revive a cleared policy.
- Reject origin events at/before the most recent configuration block, and future origin blocks. This deliberately also rejects same-block configuration/event races.
- `totalDebtBase == 0` emits `NoPosition`, even when Aave returns `uint256.max` health. It is not reported as Healthy.
- Health **at or above** the per-policy threshold emits `Healthy`. Every spend needs currently below-threshold health. There is no V2-style recovery latch that continues spending above the trigger.
- Recheck supported position, then bound amount by **`min(needed, cap - spent, reserveBalance)`**. `_needed()` receives the remaining-budget/reserve bound first; full-width product comparisons cap potentially overflowing quotients before division/round-up. TopUp propagates the bound backwards through its conversion stages rather than materializing an unbounded target amount.
- Repay computes desired debt reduction toward the target from aggregate collateral/liquidation threshold, converts through the live USDC oracle price to native USDC units, and additionally caps at the current USDC variable-debt-token balance. It calls `repay(USDC, exactAmount, 2, position)`, never an unlimited repayment.
- TopUp computes the extra liquidation-adjusted collateral needed, uses WETH's current reserve liquidation threshold and oracle price, rounds up into WETH units, and calls `supply(WETH, exactAmount, position, 0)`.
- The selected vault approves **exactly** that amount to the fixed pool and resets allowance to **zero** after success. Only actual returned/moved repayment is charged. A revert rolls back approvals, budget, vault balance and callback replay marking atomically.
- Emit executed amount and before/after health, or an explicit skip. Repay never draws WETH; TopUp never draws USDC. There is no take-profit, Aave withdrawal, price-manipulation helper, live borrowing script or UI API.

## Reproducible checks

Run from `contracts/`. Public environment variables below apply to the shell process, not `.env`. No account/key/wallet flags are needed.

```powershell
$env:Path = "$env:USERPROFILE\.foundry\bin;$env:Path"
$env:V3_RUN_FORK = 'true'
forge test -vv
forge fmt --check
forge build --sizes
```

Observed after hardening: **112 passed, 0 failed, 0 skipped** across five suites: 62 unchanged V1/V2 tests, 46 V3 local tests and four V3 fork tests. Without `V3_RUN_FORK=true`, the four RPC-dependent fork tests explicitly skip; an offline green run alone is not fork verification.

`forge fmt --check` exits 0. `forge build --sizes` exits 0; all deployed V3 contracts are below EIP-170/EIP-3860 limits. Forge emits non-blocking style/lint notices, including inherited V1/V2 notices; this is not a claim of a warning-free static audit.

| V3 contract | Runtime bytes |
| --- | ---: |
| Policy | 6,220 |
| Callback | 6,550 |
| Reactive | 4,723 |
| Each reserve | 3,284 |

Coverage includes both native-unit budget calculations, fuzzed three-way bounds, allowance resets, partial actual repayment, failed approval/Aave rollback, pool revocation/fake pool rejection, zero debt, exact threshold, configurable higher thresholds, clear/re-register accounting, stale/in-flight callbacks, authentication/replay, smart-account attribution, per-pool validation, selected-reserve isolation, owner-only withdrawals, status-log replay and the 10-policy limit.

## Real-Aave fork spending and gas

The fixture creates a **local fork-only** position by depositing/supplying 1 WETH and borrowing USDC at approximately 50% LTV through the real pool. It does not fabricate Aave account data or modify oracle prices. Initial observed HF is `1700621456446134748` (~1.70062). The spending tests register threshold **1.80**, target **2.00**; their fork positions are therefore genuinely below their chosen threshold. The Healthy test uses threshold **1.30** and does not spend.

| Path | Measured target-call gas | Amount spent | Health afterward |
| --- | ---: | ---: | ---: |
| Repay | **403,972** | `119243345` USDC units (119.243345 USDC) | `2000000000163930807` |
| TopUp | **395,426** | `176040671734876085` WETH units | `2000000000007534709` |
| Healthy skip | **140,381** | 0 | Unchanged |

Measurement is the `gasleft` delta around a call explicitly limited to **800,000 gas**, after cooling the target, registry, vaults, pool, data provider, oracle and relevant token accounts/storage. It includes local caller call/encoding overhead. It is **not** full transaction gas, full cold-network worst-case gas, proxy/system settlement overhead, an L1 fee, or a mainnet estimate. The proxy address is impersonated only inside the local fork. The 800,000 target limit remains the starting value; actual delivered-proxy receipts still need measurement before any live scalability claim.

Repay reduced real fork debt and left WETH reserve unchanged. TopUp increased real fork collateral with unchanged debt and USDC reserve. Both allowances were zero afterward. The Healthy test feeds the actual registration event into the Lasna fork, synthesizes an origin envelope using current feed round values, invokes the real Lasna system request path, and verifies the matching local `ProtectionSkipped(Healthy)` event on Base. **The origin block/transaction hashes in that envelope are labelled synthetic in the test. This is not autonomous live delivery.**

Both post-run fee-debt reads are asserted **0 on their respective forks**:

- Base proxy `0x476F44b11F5C942c58f4c8E3d0300E5710743585`: `debt(V3_CALLBACK)`.
- Lasna system `0x8888888888888888888888888888888888888888`: `debt(V3_REACTIVE)`.

These zero reads do not prove live fees were accrued and settled: no live V3 contracts exist, and target-call impersonation does not run the live delivery/settlement machinery. After a separately approved live run, verify **both debts again**. Include Base receipt `l1Fee`; Forge's displayed `Paid` excludes it. Lasna funding is lREACT even when Forge labels the currency ETH.

## Deployment rehearsal and staged script

```powershell
$env:V3_OWNER = '0x9fBd7E89deCa5480619518f7cAd793E5c6FAbb53'
forge script script/DeployV3.s.sol:DeployV3 --sig 'run()' -vv
```

Final observed rehearsal: Base block **66999586**, Lasna block **9873195**, exit 0, script gas **4,793,012**, matching callback/subscriber wiring and **both simulated fee debts zero**. `run()` uses fork/prank calls only; it makes no broadcast transaction list. It checks every fresh contract against all historical V1/V2 deployment addresses and checks the five new addresses are mutually distinct.

| Public key | Rehearsal-only value — NOT a deployed V3 address |
| --- | --- |
| `V3_POOL` | `0x8bAB6d1b75f19e9eD9fCe8b9BD338844fF79aE27` (existing Aave pool) |
| `V3_POLICY` | `0x45F935Be5dEa4Bc45CD055f1b997B9666Dd374BB` |
| `V3_CALLBACK` | `0x95Beab5C2Cc9B5B703628331488b4E20c2f53eD1` |
| `V3_REACTIVE` | `0x439e15Ab9d50a1795213279CD88E52AF7fACaCAD` |
| `V3_RESERVE_WETH` | `0xE148Ca2b5DB61EE824335Dd3B9f805A2Fd5Ae7B5` |
| `V3_RESERVE_USDC` | `0x49F1A811234E386bb339AaF7e39B77cAAF7Cb541` |
| `V3_OWNER` | `0x9fBd7E89deCa5480619518f7cAd793E5c6FAbb53` (existing public operator wallet, not a new contract) |

Do not save simulation-only addresses as live configuration. The script never reads or overwrites V2 env keys and has no env-file writer. The existing Aave pool is not redeployed.

For a later **separately approved** deployment, the same script has four entry points. Simulate each first. Every subsequent stage requires actual earlier deployed addresses; do not treat the full rehearsal as those deployments.

| Order | Entry point | RPC | Required additional public V3 keys |
| --- | --- | --- | --- |
| 1 | `deployPolicy()` | Base | `V3_OWNER`; optional `V3_POOL` must equal the fixed pool |
| 2 | `deployReactive()` | Lasna | `V3_POLICY`; resolves feed via a fresh Base fork |
| 3 | `deployCallback()` | Base | `V3_POLICY`, `V3_REACTIVE`; verifies subscriber on Lasna |
| 4 | `wireReactive()` | Lasna | All seven keys; verifies Base callback/vault wiring and current source |

Stage 3 creates the callback and two vaults, sets the one-time policy callback, and explicitly allowlists the pool. Stage 2 assigns 0.25 lREACT gas funding; stage 3 assigns 0.001 Base ETH gas funding. These are starting allocations, not fee guarantees, and do not fund protection reserves or create a lending position. Stage 3 is multiple transactions, not an atomic deployment bundle; inspect partial receipts before retrying after any future broadcast failure.

Stage 1 was additionally simulated at the pinned Base block, with **no broadcast flag**:

```powershell
forge script script/DeployV3.s.sol:DeployV3 --sig 'deployPolicy()' `
  --rpc-url https://sepolia.base.org `
  --sender 0x9fBd7E89deCa5480619518f7cAd793E5c6FAbb53 `
  --fork-block-number 66997648 -vv
```

Observed exit 0 / `SIMULATION COMPLETE`, estimated gas **1,577,010**, displayed execution estimate **0.00001734711 ETH**. This estimate excludes any unreported Base L1 component. Only local `dry-run` artifacts were produced. Stages 2–4 were exercised through the equivalent full two-fork rehearsal, not as independent live-address stage commands, because phase 1 ends before deployment.

## What remains deliberately unproven

- **Live V3 registration, subscription propagation, a real origin AnswerUpdated receipt, automatic Lasna reaction, authenticated delivered Base receipt, and live fee settlement.** Stop before signing/broadcasting, as requested. A genuinely live Healthy skip would be sufficient future phase-1 transport evidence; unsafe spending is not required.
- Feed timing/heartbeat/deviation and latency guarantees. There is no timer, oracle-price override, manual production trigger, or fabricated live receipt.
- The pending set recovers full-then-clear reordering within its 10-key capacity without redelivery. Missed clears and reorder backlogs beyond that bound still have no guaranteed liveness. Inspect `PolicyQueued`, `PolicyTracked` and `Pending policy limit` failures; a later owner-approved, funded re-registration emits a fresh revision. Do not assume the network retries reverted reactions. No background reconciliation, batching or scale machinery is included.
- Admission approval and nonzero funding are not continuing gas guarantees. An approved position can later empty its reserve or repay its debt without clearing its policy. Pool/admission revocation does not stop callback dispatch. The operator must onboard trusted positions, monitor the shared gas budget and coordinate position-owner clears; the registry owner has no forced-clear or custody override.
- The fixed feed subscription does not cover every possible debt/collateral event. It is not continuous HF monitoring. Changing position composition, E-mode, oracle configuration or liquidity can make later execution skip/revert. Aave reverts preserve custody; failed delivery does not imply automatic retry.
- Broad/production protection, multi-asset policies, per-user factories, live position creation, scale, take-profit, withdrawals from Aave, and all UI work remain out of scope. No dashboard change is necessary for this contract deliverable.
