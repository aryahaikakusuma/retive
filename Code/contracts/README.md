# Retive contracts

This is the Foundry workspace. Run the commands below from `contracts/`. The separate demo UI lives in [`../frontend/`](../frontend/); see the [repository guide](../README.md) to run it.

Reactive Omni buildathon, **Every Second Counts** track. Phase 1 protects one mock lending position through:

```text
Base Sepolia                         Lasna                      Base Sepolia
MockLendingProtocol                  RetiveReactive             RetiveCallback
HealthFactorUpdated(user, HF) ------> react(log) --------------> protect(sender, eventId)
                                     onlySystem                 onlyServiceProvider
                                     HF < 1.3                   onlyCallbackSender
                                     requestCallbackV_1_0       transfer rUSD -> repay debt
```

**Status: Phase 1 live loop verified.** A Base price drop triggered a Lasna reaction and an authenticated Base callback that transferred 0.25 rUSD and reduced debt from 1 to 0.75 rUSD, restoring health to 1.6. The observed Base block-timestamp delta was 1 second across 5 blocks; this is one measurement, not a latency guarantee. Both fee debts are zero. See [transaction proofs](docs/TRANSACTION-PROOFS.md).

This is a testnet mock, not production liquidation protection. The owner simulates price drops; there is no real oracle, liquidation engine, interest, or real lending integration. Protection does not depend on a frontend or off-chain bot.

## V2: live-verified TopUp recovery

V2 adds an isolated ETH collateral vault, beneficiary-aware deposits, and exclusive Off/Repay/TopUp actions. **TopUp recovery is live-proven**: three capped ETH additions restored HF from 1.30 to at least 2.00, with unchanged 1 rUSD debt and untouched 0.5 rUSD reserve, followed by a Healthy skip. The observed trigger-to-final-spend interval was 3.8 seconds using Base RPC millisecond timestamps; this is one run, not a latency guarantee. See [V2 recovery proof](docs/V2-RECOVERY-PROOF.md). Separate V2 Repay proof remains deferred. See [V2 staged deployment evidence](docs/V2-DEPLOYMENT-PROOFS.md). The fixed top-up cap is 0.00025 ETH; default mode is Off. V2 starts recovery at health ≤1.30 and continues in capped callbacks toward 2.00, stopping on observed recovery, selected-reserve depletion, or action changes. V1 source and proof are preserved. See [V2 funding, deployment stages, and acceptance checks](docs/V2-TOP-UP.md).

## Contracts

| File | Role |
| --- | --- |
| `src/MockLendingProtocol.sol` | Native test ETH collateral, rUSD debt, owner-controlled price; creates MockUSD at deployment. |
| `src/MockUSD.sol` | Fixed-supply test ERC-20 with no monetary value. Borrowing transfers tokens from protocol inventory. |
| `src/RetiveReactive.sol` | One user-specific subscription; validates logs, deduplicates origin events, requests a 500,000-gas callback. |
| `src/RetiveCallback.sol` | Authenticates proxy and reactive contract; rechecks current health; spends only a user-funded rUSD reserve. |

Gas funds and protection funds are separate. Native lREACT funds the reactive contract; Base Sepolia ETH funds callbacks; rUSD funds repayment. Only the protected user can deposit/withdraw the tracked rUSD reserve. Use `fundReserve()`, not a direct token transfer.

### Deterministic demo

All token/price/health values use 18 decimals. Liquidation threshold is 80%.

| State | Collateral | ETH price in mock USD | Debt | Health factor | Repayment reserve |
| --- | --- | --- | --- | --- | --- |
| Prepared | 0.001 test ETH | 2,000 | 1 rUSD | 1.6 | 0.5 rUSD |
| Price drop | 0.001 test ETH | 1,500 | 1 rUSD | 1.2 | 0.5 rUSD |
| Protected | 0.001 test ETH | 1,500 | 0.75 rUSD | 1.6 | 0.25 rUSD |

Health factor = collateral value × 80% / debt. Protection triggers strictly below 1.3. Each action repays at most 0.25 rUSD, remaining debt, or available reserve, whichever is smallest.

## Local setup and tests

Prerequisites: Git and Foundry with Solidity 0.8.29 support. Run all commands below from the repository's `contracts/` directory (not the root or `frontend/`). PowerShell commands:

```powershell
# If Foundry is installed but not on PATH:
$env:Path = "$env:USERPROFILE\.foundry\bin;$env:Path"

# Pinned Omni library; includes its pinned forge-std test/script dependency.
forge install Reactive-Network/reactive-lib-omni@3ade0dcf1d27e67e5783ef807e73a1b9e0c0cce8 --no-git
forge test -vv
forge fmt --check
forge build --sizes
```

`lib/` is ignored; run the install command after a fresh clone. Compilation uses the Shanghai EVM target because the live Lasna system proxy uses `PUSH0`. The already-deployed Base lending/token were built with Paris; use `--evm-version paris` when reproducing or verifying those two historical deployments, not for subsequent deployment scripts. Tests use a local transport double for the system/proxy. They cover token movement, narrow subscription, callback payload, authentication, replay handling, stale callbacks, threshold boundaries, empty/small reserves, debt caps, access controls, and inherited fee payment. They do not validate live network delivery or fee economics.

## Claim testnet funds

1. Claim **Base Sepolia** ETH from [Coinbase Developer Platform](https://portal.cdp.coinbase.com/onchain-tools/faucet). [Base's faucet list](https://docs.base.org/get-started/get-funds) lists up to 0.1 ETH per 24 hours; actual availability is provider-dependent. Backup: [Alchemy](https://www.alchemy.com/faucets/base-sepolia).
2. Obtain lREACT using the [official Reactive faucet instructions](https://dev.reactive.network/reactive-mainnet). On **Base Sepolia only**, send test ETH to `0x2afaFD298b23b62760711756088F75B7409f5967` from your deployer wallet. The documented rate is 1 test ETH to 100 lREACT: 0.01 test ETH should yield 1 lREACT to the same address on Lasna. Do not exceed the documented 5 ETH per-transfer limit.
3. Keep Base Sepolia ETH for deployment, collateral, and callback gas. Do not convert your entire balance. The above is a starting budget, not a guarantee of sufficient funds; estimate gas before broadcasting.

Never send mainnet ETH to these testnet addresses. Never paste a seed phrase or private key into chat, source files, or `.env`.

| Network | Chain ID | RPC | Explorer |
| --- | --- | --- | --- |
| Base Sepolia | 84532 | `https://sepolia.base.org` | https://sepolia.basescan.org |
| Reactive Lasna | 5318007 | `https://lasna-rpc.rnk.dev/` | https://lasna.reactscan.net |

Lasna currency: **lREACT**. System contract: `0x8888888888888888888888888888888888888888`. Base Sepolia callback proxy: `0x476F44b11F5C942c58f4c8E3d0300E5710743585`.

## Staged deployment — operator confirmation required

No script broadcasts unless you add `--broadcast`. Review the target chain, sender, addresses, value, and simulation before signing. Use a dedicated testnet-only wallet. Scripts deliberately use the same address as deployer and protected user.

```powershell
Copy-Item .env.example .env
# Edit .env: DEPLOYER_ADDRESS is your PUBLIC wallet address.
# Foundry loads .env automatically. Keep its private keys out of this file.

# Run this yourself in a private terminal: prompts for key and keystore password.
cast wallet import retive-testnet --interactive
cast wallet address --account retive-testnet
# Confirm it equals DEPLOYER_ADDRESS before continuing.

$base = 'https://sepolia.base.org'
$lasna = 'https://lasna-rpc.rnk.dev/'
cast chain-id --rpc-url $base
cast chain-id --rpc-url $lasna
cast code 0x8888888888888888888888888888888888888888 --rpc-url $lasna
cast code 0x476F44b11F5C942c58f4c8E3d0300E5710743585 --rpc-url $base
```

Expected chain IDs: 84532 and 5318007. Both code queries must return nonempty bytecode. Native contract funding defaults in `.env.example` are 0.25 lREACT and 0.001 Base Sepolia ETH; deployment gas is additional.

Run the following stages **one at a time**. First simulate the command as written. After explicit approval, repeat it with `--broadcast`. Save addresses from the **broadcast** output into `.env` before proceeding, not from a dry run. If a stage partially broadcasts and fails, inspect its receipts before retrying; do not blindly deploy again.

```powershell
# 1. Base: deploy lending and its mock token. Save LENDING_ADDRESS and TOKEN_ADDRESS.
forge script script/Deploy.s.sol:Deploy --sig 'deployBase()' --rpc-url $base --account retive-testnet

# 2. Lasna: deploy the funded subscriber. Save REACTIVE_ADDRESS.
forge script script/Deploy.s.sol:Deploy --sig 'deployReactive()' --rpc-url $lasna --account retive-testnet

# 3. Base: deploy funded callback, authorizing REACTIVE_ADDRESS. Save CALLBACK_ADDRESS.
forge script script/Deploy.s.sol:Deploy --sig 'deployCallback()' --rpc-url $base --account retive-testnet

# 4. Lasna: set recipient once. A wrong immutable sender/recipient requires redeployment.
forge script script/Deploy.s.sol:Deploy --sig 'wireReactive()' --rpc-url $lasna --account retive-testnet

# 5. Base: deposit collateral, borrow, approve, fund reserve. Use a fresh position.
forge script script/Deploy.s.sol:Deploy --sig 'preparePosition()' --rpc-url $base --account retive-testnet
```

Check the pre-trigger checklist in [transaction proofs](docs/TRANSACTION-PROOFS.md), including active subscription, matching configurations, and zero fee debt. Then simulate and, once approved, broadcast the trigger:

```powershell
# 6. Base: owner simulates the 2000 -> 1500 price drop.
forge script script/Deploy.s.sol:Deploy --sig 'triggerPriceDrop()' --rpc-url $base --account retive-testnet
```

Do not manually call `protect()` to claim a live loop. It must arrive from the real proxy, after a real Lasna reactive transaction. Keep deployment receipts in local `broadcast/`; copy only public addresses/hashes to the proof document.

## Inspect results and fee debt

Set these PowerShell variables to the public addresses from `.env` (PowerShell does not automatically import `.env`):

```powershell
$user = 'YOUR_PUBLIC_WALLET_ADDRESS'
$lending = 'DEPLOYED_LENDING_ADDRESS'
$reactive = 'DEPLOYED_REACTIVE_ADDRESS'
$callback = 'DEPLOYED_CALLBACK_ADDRESS'
$system = '0x8888888888888888888888888888888888888888'
$proxy = '0x476F44b11F5C942c58f4c8E3d0300E5710743585'

cast call $lending 'positions(address)(uint256,uint256)' $user --rpc-url $base
cast call $lending 'healthFactor(address)(uint256)' $user --rpc-url $base
cast call $callback 'reserve()(uint256)' --rpc-url $base
cast call $reactive 'callback()(address)' --rpc-url $lasna
cast call $callback '_CALLBACK_SENDER()(address)' --rpc-url $base
cast balance $reactive --rpc-url $lasna
cast balance $callback --rpc-url $base
cast call $system 'debt(address)(uint256)' $reactive --rpc-url $lasna
cast call $proxy 'debt(address)(uint256)' $callback --rpc-url $base
cast call $system 'reserves(address)(uint256)' $reactive --rpc-url $lasna
cast call $proxy 'reserves(address)(uint256)' $callback --rpc-url $base
```

Any positive fee debt blocks delivery. A direct native-token transfer does not clear existing debt by itself. After approval, fund through `depositTo(address)` to settle debt and credit remaining reserves:

```powershell
# These send transactions. Review amounts and obtain operator approval first.
cast send $system 'depositTo(address)' $reactive --value 0.1ether --rpc-url $lasna --account retive-testnet
cast send $proxy 'depositTo(address)' $callback --value 0.001ether --rpc-url $base --account retive-testnet
```

Alternatively, top up the contract itself and call its `coverDebt()`. Do not send funds directly to the system/proxy without `depositTo(target)`; that credits the sender instead of the intended contract.

Find `ProtectionRequested` on Lasna. Its `originTxHash` links to the Base event; its `eventId` must match `ProtectionExecuted` in the Base callback. You can query recorded callback delivery using the Lasna transaction hash:

```powershell
$reactTxHash = 'ACTUAL_LASNA_TRANSACTION_HASH'
cast call $system 'getCallbacks(uint256)((uint256,address,uint256,uint256,uint256,bytes)[])' $reactTxHash --rpc-url $lasna
```

An empty result can mean delivery has not been recorded yet. Inspect both explorer receipts and state rather than assuming success.

## Phase 1 limits

- One protected user per reactive/callback pair. Threshold and repayment amount are immutable; scripts set 1.3 and 0.25 rUSD.
- Duplicate origin logs request only once; duplicate callback IDs cannot spend twice. Distinct callbacks recheck current health before spending.
- A repayment emits another health update. If it remains unsafe, additional partial repayments may follow until healthy or the reserve is empty. Each distinct delivered request can incur fees, even if skipped.
- Empty reserves skip without reverting. Refilling tokens or settling fee debt does not guarantee redelivery of an old event. After recovery, trigger a new health update, for example another owner-authorized small price drop. There is no retry scheduler.
- Callback gas is fixed at 500,000. Local contract gas fits; real proxy accounting overhead still requires live validation. Redeploy with a larger limit if live receipts show insufficient gas.
- Do not transfer rUSD directly to the callback: only `fundReserve()` tracks deposits. Native fee funding is not a user-withdrawable reserve; fund it conservatively.
- Use `withdrawReserve()` to remove unused rUSD; use `repay()` and then `withdraw()` on the lending mock to recover test collateral when safe.
- Demo scripts are staged and are not blindly rerunnable. Use fresh deployments for a clean repeat of the exact 2000 -> 1500 scenario.
- The frontend has interactive Demo and read-only Live modes. V1 repayment is live-proven; the historical timestamp observation is not a latency guarantee. V2 TopUp is live-verified through three capped spends and a terminal Healthy skip; separate V2 Repay proof is deferred. Configurable thresholds, general onboarding, and signed frontend controls remain outside this milestone.

[Build notes and verified API sources](docs/BUILD-NOTES.md)
