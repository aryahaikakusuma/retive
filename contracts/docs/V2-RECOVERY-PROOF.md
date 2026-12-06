# V2 live TopUp recovery proof

**Verified:** an operator-signed Base Sepolia price drop caused four Reactive Lasna reactions and four authenticated Base callback deliveries: three capped ETH collateral additions, followed by one Healthy skip. No manual `protect()` call or off-chain keeper was used. Recovery restored health from **1.30 to at least 2.00**, with debt unchanged.

This is one testnet mock-position demonstration, not production liquidation protection. V2 Repay is not covered; [historical V1 repayment proof](TRANSACTION-PROOFS.md) remains separate.

Machine-readable receipt, event, state, fee, and timing evidence: [v2-top-up-proof.json](v2-top-up-proof.json). Setup receipts: [V2 staged deployment evidence](V2-DEPLOYMENT-PROOFS.md).

## Contracts

| Network | Contract | Address |
| --- | --- | --- |
| Base Sepolia / 84532 | Lending | `0x6Be88456308d2f3E91407485a4aFCda5f5262b4D` |
| Base Sepolia / 84532 | Mock rUSD | `0x3e154907cbcA2A6B1D1cB8bB82769C6CCcf88989` |
| Base Sepolia / 84532 | Callback | `0xAa8d06A329fc6c4E5277d32ba7E735Cb482D08cA` |
| Base Sepolia / 84532 | Collateral vault | `0x45DD2Dc842CDB84743626FB20258AF06fD65E3d8` |
| Reactive Lasna / 5318007 | Reactive | `0xA41A6D130d6CCB0cC72F8D0FCaC87EB874769192` |

Protected user: `0x9fBd7E89deCa5480619518f7cAd793E5c6FAbb53`. Base callback proxy: `0x476F44b11F5C942c58f4c8E3d0300E5710743585`. Lasna system: `0x8888888888888888888888888888888888888888`.

## Trigger and complete callback chain

[Trigger transaction](https://sepolia.basescan.org/tx/0xbf5413aa9cea636fd692ee3acebf99cfb7b530a2bdf0512a850c64f32d5fe79c): `0xbf5413aa9cea636fd692ee3acebf99cfb7b530a2bdf0512a850c64f32d5fe79c`, Base block **66786587**, nonce 16, successful zero-value call from the protected user to `simulatePriceDrop(user, 1625e18)` on V2 lending. This is later than the mode-configuration block **66781375**.

The mock price fell from $2,000 to $1,625. The emitted health event was exactly `1300000000000000000` (HF 1.30), at source log index 16. Its receipt used 35,279 gas at 6,000,000 wei; L1 fee was 19,230 wei. Combined trigger fee was **0.000000211674019230 ETH**, separate from collateral and subsequent execution costs.

| Step | Lasna reaction receipt | Base callback receipt | Result |
| --- | --- | --- | --- |
| 1 | [0xfb43…bbb0](https://lasna.reactscan.net/tx/0xfb43afdedb3261213d55d633f395f4d321e325ae6c5bf657b6530b73e762bbb0), block 9834011 | [0x3dda…090b](https://sepolia.basescan.org/tx/0x3ddaac58bd607b507da3f0364e0fe2dd02ae0a8bbffb6793c6cc10a7380c090b), block 66786595 | Add 0.00025 ETH; HF 1.625 |
| 2 | [0x3cf2…e47a](https://lasna.reactscan.net/tx/0x3cf295f3175805980b542e2df7ec77ffb9e23b889a5366ec76fbf4569886e47a), block 9834012 | [0xd5c8…af88](https://sepolia.basescan.org/tx/0xd5c80ab100a8576d080a7617a93c1bce3b812f48fd6def5282557ee078e8af88), block 66786600 | Add 0.00025 ETH; HF 1.95 |
| 3 | [0x5c6f…ea06](https://lasna.reactscan.net/tx/0x5c6f78a14d5cd6f3671d88b7cbda2d8f4107ad67e1fb53561ec40da3e061ea06), block 9834013 | [0x4d8c…e714](https://sepolia.basescan.org/tx/0x4d8ccd34980ceefefd2557b8ad1a423aa80f11ecd1a21540517e19c90498e714), block 66786606 | Add 0.000038461538461539 ETH; HF ≥2.00 |
| Terminal | [0x0c10…535e](https://lasna.reactscan.net/tx/0x0c108332c4e6eca349fef4381bb0681d66e739cb10eef89fa3656161e42c535e), block 9834014 | [0xc6ae…ff8a](https://sepolia.basescan.org/tx/0xc6aec81bdd0fb13ec24783208c416234c644b96ad32de947142fac742b02ff8a), block 66786611 | Healthy skip; no spend |

Each spending callback's newly emitted lending health event is the next reaction's source, including the terminal skip. All nine transaction receipts (trigger, four reactions, four callback deliveries) have status `0x1`; Lasna reaction receipts have type `r`.

| Step | Source health log index | Independently recomputed event ID |
| --- | --- | --- |
| 1 | 16 in trigger | `0x40fb4d3cf34caf1b9c04e67426801d6297a885f0d0690488038cc771fb6c8344` |
| 2 | 53 in callback 1 | `0x89ae154fbfab12ebff2555effc01c4c6be3e530afe42cd7ee8b0c82ba59c4824` |
| 3 | 43 in callback 2 | `0xe1adaf50a1dab883cc5cb4f6ddc35657d9317c2f159a0692cac7e035cfb2e08f` |
| Terminal | 61 in callback 3 | `0x4f143ae6220fd9d42a197220bed69e3088cb27f8f107db1df4979dab3f406f13` |

## Historical state verification

Each row was independently read at its Base block, not inferred only from event text. Debt remained **1 rUSD** and tracked repayment reserve remained **0.5 rUSD** at every checkpoint.

| Checkpoint / Base block | Collateral ETH | HF | Vault ETH | Recovery active |
| --- | --- | --- | --- | --- |
| Before trigger / 66786586 | 0.001 | 1.60 | 0.0006 | false |
| Trigger / 66786587 | 0.001 | 1.30 | 0.0006 | false |
| Spend 1 / 66786595 | 0.00125 | 1.625 | 0.00035 | true |
| Spend 2 / 66786600 | 0.0015 | 1.95 | 0.0001 | true |
| Spend 3 / 66786606 | 0.001538461538461539 | 2.0000000000000007 | 0.000061538461538461 | false |
| Healthy skip / 66786611 | 0.001538461538461539 | 2.0000000000000007 | 0.000061538461538461 | false |

Total protection spend: **538461538461539 wei**. Each spend stayed within the 250000000000000 wei cap. The final step used only the rounded-up amount needed to reach target; no repayment fallback occurred. Native vault balance and tracked reserve agree; callback rUSD balance and tracked repayment reserve agree. Depletion nonce remains zero.

## Verification method and execution funding

- Recomputed all four IDs using `keccak256(abi.encode(chainId, lending, sourceBlockHash, sourceTxHash, sourceLogIndex))`.
- Matched source health events to Reactive `ProtectionRequested` and Base `ProtectionExecuted` / `ProtectionSkipped` events.
- Checked the Lasna system request's ABI payload, recipient, 500,000 gas limit, event ID, and source block. Checked delivered proxy calldata with the authorized Reactive sender substituted into `protect(address,bytes32,uint256)`.
- Matched every `ProtectionExecuted` amount to vault `ToppedUp` and lending `CollateralAdded` logs, including the correct protected user and vault payer.
- Verified all four event IDs are marked processed. Terminal `ProtectionSkipped` reason is **3 / Healthy**, with no lending/vault logs or spending.
- Base proxy-delivery receipts used 188,941; 173,678; 175,913; and 122,544 gas, respectively. Delivery succeeded with the configured 500,000 callback limit in this run; this does not establish a universal gas bound.
- No transaction was signed or sent by the verifier; only public RPC data was used. V1 proof files were preserved and their SHA-256 hashes checked.

Execution funding is separate from protection funds:

| Balance | Immediately before cycle | After terminal delivery | Decrease |
| --- | --- | --- | --- |
| Base callback gas ETH | 0.0009982531516 at block 66786586 | 0.0009929627236 at block 66786611 | 0.000005290428 ETH |
| Reactive gas lREACT | 0.2198718 at block 9834010 | 0.1596154 at block 9834014 | 0.0602564 lREACT |

These balance decreases include the Healthy skip and reflect execution funding, not just outer transaction receipt gas. Callback proxy debt was **zero** at Base snapshot **66786782**; Reactive system debt was **zero** at Lasna snapshot **9834239**. The exact V2 filter remained active in filter-set version **23172**. These are historical snapshots, not continuing funding guarantees.

## Observed timing

Using Base RPC block-header `timestampMs` values:

- Trigger: **1796279186200 ms**.
- First spend: **1796279187800 ms**, **1.6 seconds** after trigger.
- Final spend: **1796279190000 ms**, **3.8 seconds** after trigger, across 19 Base blocks.
- Terminal Healthy skip: **1796279191000 ms**, **4.8 seconds** after trigger.

The standard whole-second `timestamp` fields differ by **4 seconds** from trigger to final spend. The 3.8-second observation uses the RPC's millisecond extension, not block-count arithmetic or cross-chain clock subtraction. It measures block inclusion times, not wallet submission or frontend latency. One testnet run is not a latency guarantee.

## Remaining submission work

Frontend Live now defaults to verified V2 addresses, with historical receipt links and separate current-status limitations. Activation checks are recorded in [frontend verification](../../frontend/README.md). The public repository, under-three-minute demo video, and DoraHacks submission still need completion. Do not rerun this fixture's fresh-position preparation or price-drop script. A separate fresh-fixture V2 Repay proof is deferred; do not present historical V1 repayment as V2 Repay evidence.
