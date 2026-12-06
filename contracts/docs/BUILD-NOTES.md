# Build notes

## Scope

V1 protects one user with an immutable threshold and partial repayment using actual mock-token transfers. Its live proof records Base event → Lasna reaction → Base callback → actual 0.25 rUSD repayment, with both fee debts zero at verification. See `TRANSACTION-PROOFS.md` and `full-loop-proof.json`. V2 adds locally tested collateral top-up and separate ETH custody; it is not deployed. The frontend supports interactive Demo and read-only Live. Neither version uses an off-chain protection bot or a real lending integration.

## Verified references (2026-11-20)

- https://dev.reactive.network/reactive-contracts
- https://dev.reactive.network/callback-contracts
- https://dev.reactive.network/economy
- https://dev.reactive.network/origins-and-destinations
- https://dev.reactive.network/reactive-mainnet
- https://docs.base.org/get-started/get-funds

Reactive Omni dependency: `Reactive-Network/reactive-lib-omni` at `3ade0dcf1d27e67e5783ef807e73a1b9e0c0cce8`. Its pinned forge-std submodule supplies the test/script helpers. EVM target is Shanghai because the live Lasna system proxy uses `PUSH0`. The first Base lending/token deployment used Paris; retain `--evm-version paris` for reproducing/verifying those historical artifacts.

## Historical V1 local verification

- `forge test -vv` after the Shanghai correction: 21 passed, 0 failed, including 256 fuzz runs.
- `forge fmt --check`: passed.
- `forge build --sizes`: successful; largest production runtime is RetiveCallback at 4,005 bytes. Lint emitted naming/performance suggestions, not compiler errors.
- Read-only RPC checks returned Base Sepolia chain ID 84532 and Lasna chain ID 5318007. The documented system and callback proxy addresses returned nonempty bytecode (239 and 218 bytes respectively). This does not prove active subscriptions or successful delivery.
- Initial local verification sent no live transactions. The later operator-signed Base deployment is recorded in `TRANSACTION-PROOFS.md`.

## V2 implementation (local only)

See `V2-TOP-UP.md`. V2 adds a separate ETH vault because inherited fee payment can spend the callback's entire native balance. V1 source and live proof remain unchanged. No V2 broadcast or live latency claim has been made.

### Prior single-step V2 verification (2026-11-23)

- `forge test -vv --fuzz-runs 1000`: 46 passed, 0 failed (21 V1, 25 V2). Each fuzz test ran at least 1,000 cases; top-up also replayed the saved failing case.
- Deterministic zero-ETH-reserve and full-rUSD-reserve boundary tests first reproduced `Only protected user`, then passed after correcting the test setup's conditional blocks. No production access-control change was needed.
- `forge fmt --check`: passed, exit 0.
- `forge build --sizes`: compiler successful, exit 0; largest production runtime is `RetiveCallbackV2` at 5,235 bytes. Naming/performance lint notes remain.
- Reviewed all eight documented deployment stages against `script/DeployV2.s.sol`, including one-time vault wiring before preparation. These stages have not been fork-simulated or broadcast for V2.
- Frontend: 47 tests passed and production build passed. Native dialog interaction, browser rendering, and real wallet behavior remain unverified for this revision.

### Capped recovery revision (2026-11-23)

- V2 starts at health ≤1.30 and continues toward 2.00 using the same per-callback caps, with an integer-rounded final partial action. Base owns the effective cycle state; Reactive forwards all valid subscribed health events, including terminal/healthy ones that may incur fees without spending. V1 remains unchanged.
- `forge test -vv --fuzz-runs 1000`: 62 passed, 0 failed (21 V1, 25 V2 regression, 16 recovery). Fuzz coverage includes final-step minimality at fractional prices and odd adjusted values, conservation, and caps. Deterministic tests cover exact-trigger transport through actual emitted logs, above-trigger continuation, exhaustion/no fallback, refill invalidation, action changes, rollback/retry, price gaps, external recovery, and current-health-at-delivery semantics.
- `forge fmt --check`: passed, exit 0.
- `forge build --sizes`: compiler successful, exit 0. Largest production runtime: `RetiveCallbackV2`, 6,505 bytes. Existing lint suggestions remain.
- Frontend tests: 49 passed, 0 failed; production build successful. Reducer/SSR tests do not verify mounted timer effects, browser appearance, modal interactions, or wallet extensions.
- Updated staged fixture: 0.0006 ETH vault, price 2,000 → 1,625, three spending callbacks totaling 538461538461539 wei. The UI default remains 0.0005 ETH and intentionally shows exhaustion at 1.95 until funded before starting.
- Read-only review found withdrawal-to-zero/refill could preserve an old cycle. Fixed with token-cycle clearing and a vault depletion nonce exposed through the effective cycle getter; both regression tests pass. Follow-up review found no further concrete issue in that fix.
- No V2 fork simulation, broadcast, signed transaction, or live proof was performed. Current-health-at-delivery semantics cannot guarantee observing transient historical recovery before a subsequent decline; this is documented and tested.

### Browser verification follow-up (2026-11-23)

- Isolated local Chromium checks passed for funded top-up to 2.00, default reserve exhaustion at 1.95, repayment to 2.00, Off, funding validation/cancellation/submission, focus restoration, reset, repeated mounted timers, route preservation, and mid-cycle Demo → Live cancellation.
- Extra 0.000039 ETH was sufficient in the actual Demo UI. Dashboard/dialog layout bounds passed at 320, 390, 540, 960, and 1440 CSS pixels. Browser error log was empty; one final desktop screenshot was inspected.
- Details: `../../frontend/docs/BROWSER-QA.md`; screenshot: `../../frontend/docs/recovery-browser-qa.png`. No application code changed during QA. Native dialog opens focused on Close rather than Amount, a non-blocking polish issue. No wallet connection, signatures, deployments, or on-chain proof were attempted.

### V2 first-stage preflight

- Public RPC snapshots: Base Sepolia chain 84532 / block 62513828 and Lasna chain 5318007 / block 9043909. Operator balances exceeded planned reserve/execution allocations; later-stage deployment fees remain to be estimated.
- `DeployV2.deployBase()` fork simulation at Base block 62513828 passed, exit 0: estimated 1,607,829 gas and 0.000017686119 ETH. No wallet flags, signature, or broadcast; no dry-run addresses saved as deployments.
- Remaining stages are blocked on verified deployment addresses and operator signatures. Full details and private-signing handoff: `V2-PREFLIGHT.md`. This supersedes the earlier note that no V2 fork simulation had been performed, but is not live deployment or recovery proof.

## Gotchas and corrections

- The configured planner model was unavailable for this revision. Performed the minimal design review directly and used a general-agent read-only review after implementation.
- A cycle flag alone cannot detect a reserve emptied and refilled between callbacks. Track vault depletion independently; do not let withdrawal of the unselected reserve invalidate the selected cycle.
- Repeated Demo callbacks keep the same `requested` phase. The timer effect must depend on the callback counter too, or the simulation stops after its first spend.

- In two V2 fuzz fixtures, an unbraced `if` guarded only `vm.prank`, leaving the following fund/withdraw call unconditional at a boundary. Keep the prank and its guarded call together in an explicit block; deterministic boundary tests now protect both cases.

- Review identified a new permissionless ETH dust-event route that could consume automation gas. V2 `depositFor` is now vault-only, with owner-only one-time wiring and a regression test. The inherited permissionless token repayment event surface remains a documented mock limitation.
- Foundry treats every `testFail*` name as the removed legacy expected-failure convention. Renamed `testFailedDeposit...` to `testDepositFailure...` and used explicit `expectRevert`.
- The interrupted frontend integration left legacy address references and query-fixture keys. Updated Live links and test caches to use deployment identity; SSR tests now exercise both V1 and V2.

- Base's public RPC rejected a broad `eth_getLogs` query: it limits ranges to 200 blocks. A bounded origin-block-to-origin+199 query found the matching callback five blocks later.
- Lasna `getCallbacks` returned an empty array even though the callback had succeeded. Correlate `ProtectionRequested` and `ProtectionExecuted` by eventId and verify the Base receipt; that index is not the sole source of delivery truth.

- The multi-transaction `preparePosition` broadcast artifact associated hashes with the wrong entries in its `transactions` array. Live RPC calldata/nonce confirmed deposit=0x55276d..., borrow=0xefb7fc..., approve=0x846764..., fundReserve=0x9891ec.... Receipts were successful, but do not label actions from local array order; inspect `eth_getTransactionByHash` and match calldata/recipient.

- Project files were relocated under `contracts/` with a separate `frontend/`. Run Foundry commands from `contracts/` and read receipts from `contracts/broadcast/`; a missing old root-level path is not a failed deployment.
- The live `rnk_getFilters` response uses `Version`, `TopicFilters`, and `Configs` (capitalized), unlike the documented lower-camel-case envelope. Filter locally by the exact reactive contract before returning results.

- Lasna deployment simulation failed with `NotActivated` when the live system proxy executed `PUSH0`. Paris was too old for the proxy. Verified its bytecode, reproduced the failure with a raw-opcode regression test, changed the project target to Shanghai, and reran the tests and fork simulation. Do not bypass simulation for this error. The historical Base lending/token deployment remains a Paris build.

- File globbing did not list Git-ignored broadcast JSON files even when they existed. Read the exact Foundry output path and confirm its receipt over RPC; an empty glob result does not prove a broadcast file is absent.

- The reader agent's configured model was unavailable. Initial file review used direct read-only tools instead.
- Foundry exists at `%USERPROFILE%\.foundry\bin` but was absent from this shell's PATH. Use that executable path or add it for the current shell.
- The first debt-cap test approved 0.5 rUSD while attempting two repayments totaling 0.9 rUSD. Corrected the test approval to 0.9; allowance checks were correctly rejecting the second payment.
- Omni authenticates the reactive **contract address**, not a deployer/ReactVM identity. Do not use legacy `vmOnly`, the old system address, or event-based callback requests.
- Callback sender is immutable. Deploy lending, then reactive, then callback, then set the reactive recipient once.
- A direct native-token top-up does not itself settle existing fee debt. Use `depositTo(address)` on the system/proxy or call `coverDebt()` after a direct top-up.
- Mock USD reserves are not callback gas funds. Native ETH/lREACT pay execution; rUSD repays the position.
- Local transport tests substitute the system/proxy. Passing them is not evidence of live subscriptions, validator delivery, fees, or end-to-end latency.
