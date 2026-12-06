# V2 staged deployment evidence

Status: **all V2 contracts deployed, wired, and position/reserves funded; preparation's two cross-chain callbacks are verified as Disabled skips.** **V2 TopUp recovery is now live-verified:** HF 1.30 → 1.625 → 1.95 → ≥2.00 through three spends and a terminal Healthy skip, with unchanged debt. See [complete recovery proof](V2-RECOVERY-PROOF.md) and [machine-readable evidence](v2-top-up-proof.json). The stages below retain their historical preflight snapshots. V1 evidence remains unchanged in `TRANSACTION-PROOFS.md` and `full-loop-proof.json`.

## Stage 1: Base Sepolia

Operator signed privately using the encrypted `retive-testnet` account. Verification used public RPC transaction/receipt data and contract calls, not sensitive cache files.

| Field | Verified value |
| --- | --- |
| Chain ID | 84532 |
| Transaction | `0xe20bfac42b58d5617e10d74fae3491573bf85de71499592d16b6acd936dff1fb` |
| Receipt status | `0x1` (success) |
| Deployment block | 63759706 |
| Block hash | `0xceb7c4ecd383d1cb6252dfcce9265086c021e71e70b2fdddca1f12dcb6fb92fa` |
| Sender / owner | `0x9fBd7E89deCa5480619518f7cAd793E5c6FAbb53` |
| Sender nonce | 7 |
| Recipient / value | Contract creation / 0 wei |
| V2 lending | `0x6Be88456308d2f3E91407485a4aFCda5f5262b4D` |
| V2 token (`token()`) | `0x3e154907cbcA2A6B1D1cB8bB82769C6CCcf88989` |
| Gas used | 1,236,792 |
| Effective gas price | 6,000,000 wei |
| L2 execution fee | 7,420,752,000,000 wei |
| Receipt `l1Fee` | 21,498,705,778,779 wei |
| Combined L1 + L2 fee | 0.000028919457778779 ETH |

Checks at Base block **63761050**:

- Transaction creation input exactly matches `forge inspect src/MockLendingV2.sol:MockLendingV2 bytecode` from the current local build.
- Lending code exists (3,602 runtime bytes); `owner()` equals the operator.
- Token runtime exactly matches `forge inspect src/MockUSD.sol:MockUSD deployedBytecode` (1,502 bytes).
- Token mint receipt credits the lending contract; its current inventory is `1000000000000000000000000` units (1,000,000 rUSD), symbol `rUSD`.
- Price is `2000000000000000000000` ($2,000); operator position is `(0, 0)`; `collateralVault()` is zero, awaiting stage 5.
- Operator Base balance is `11657126702086166` wei (0.011657126702086166 ETH).
- Both addresses are separate from V1. Frontend Live still uses V1.

Fee gotcha: Forge's displayed `Paid` amount here is only gas used times effective gas price. The RPC receipt additionally reports an L1 fee; do not present the displayed amount as the total wallet cost.

## Stage 2: Lasna dry run only

Verified chain ID **5318007**, fork block **9276483**, operator nonce **2**, and balance **823084299999180843 wei** (0.823084299999180843 lREACT).

Simulation used the verified Base V2 lending address, the operator above, and `V2_REACTIVE_FUNDING_WEI=250000000000000000` (0.25 lREACT). Public values were set only in the tool process environment; `.env` was not edited.

```powershell
$env:DEPLOYER_ADDRESS = '0x9fBd7E89deCa5480619518f7cAd793E5c6FAbb53'
$env:V2_LENDING_ADDRESS = '0x6Be88456308d2f3E91407485a4aFCda5f5262b4D'
$env:V2_REACTIVE_FUNDING_WEI = '250000000000000000'
& "$env:USERPROFILE\.foundry\bin\forge.exe" script script/DeployV2.s.sol:DeployV2 --sig 'deployReactive()' --rpc-url https://lasna-rpc.rnk.dev/ --sender 0x9fBd7E89deCa5480619518f7cAd793E5c6FAbb53 --fork-block-number 9276483
```

Observed exit 0:

```text
Script ran successfully.
Chain 5318007
Estimated gas price: 175.001135751 gwei
Estimated total gas used for script: 987810
Estimated amount required: 0.17286787190619531 ETH
SIMULATION COMPLETE.
```

Forge labels the native currency `ETH`; on this chain it is **lREACT**. Budget the estimated gas plus 0.25 lREACT deployment value: **0.42286787190619531 lREACT**. The snapshot balance exceeds this estimate; prices and balances can change before signing.

No wallet flag, signature, or broadcast was used. No simulated address was recorded as deployed. Dry-run artifacts are not proof of deployment, subscription activation, or live callback delivery.

## Stage 2: verified Lasna deployment

The operator approved and privately signed this stage. Initial keystore decryption failed before signing; at Lasna block 9278451, confirmed and pending nonces remained 2 and the balance was unchanged. A standalone local `cast wallet address --account retive-testnet` unlock succeeded before the operator retried. No password was requested in chat or saved by the agent. The exact cause of the initial prompt failure was not established.

| Field | Verified value |
| --- | --- |
| Chain ID | 5318007 |
| Transaction | `0x10933735d7473d171c74788641b5626c5ae2f71c50b92e9c2fd23d70e0896338` |
| Receipt status | `0x1`, `err: null` |
| Deployment block | 9280351 |
| Block hash | `0x63804022873b5013c29c49213fa360e121ae5c11c4526ac08876153149b4fd6a` |
| V2 Reactive | `0xA41A6D130d6CCB0cC72F8D0FCaC87EB874769192` |
| Sender / owner / protected user | `0x9fBd7E89deCa5480619518f7cAd793E5c6FAbb53` |
| Sender nonce | 2 |
| Recipient / deployment value | Contract creation / 0.25 lREACT |
| Gas used | 759,854 |
| Transaction `gasPrice` | 100,000,000,001 wei |
| Receipt `effectiveGasPrice` | 0 (not consistent with observed wallet cost) |
| Operator balance at block 9280350 | 823084299999180843 wei |
| Operator balance at block 9280351 | 497098899998420989 wei |
| Balance delta less deployment value | 75985400000759854 wei (0.075985400000759854 lREACT) |

Checks at Lasna block **9281729**:

- Creation input exactly matches current local `RetiveReactiveV2` creation bytecode plus ABI-encoded `(84532, V2 lending, operator)` constructor arguments.
- Runtime code exists (3,182 bytes). Owner and protected user match the operator, `originChainId()` is 84532, and `lending()` is the verified V2 Base lending address.
- `_SERVICE_PROVIDER()` is `0x8888888888888888888888888888888888888888`; threshold is `1300000000000000000`; callback gas limit is 500,000.
- `callback()` is zero, awaiting stage 4. Contract balance is `250000000000000000` wei; system fee debt is zero.
- Deployment receipt contains the system subscription log for this Reactive contract, Base chain, V2 lending, health event, and indexed user.

Active subscription independently checked with `rnk_getFilters` (filter-set version **15831**):

```json
{
  "Uid": "0x26855d2273bd3b0dfa71169dcffc5bca",
  "ChainId": 84532,
  "Contract": "0x6be88456308d2f3e91407485a4afcda5f5262b4d",
  "Topics": [
    "0xb915826c98c239d7f781f1dfc312a21f2dbf81c03bbdacc3305a35dcfe27e56f",
    "0x0000000000000000000000009fbd7e89deca5480619518f7cad793e5c6fabb53",
    null,
    null
  ],
  "Configs": [{
    "Contract": "0xa41a6d130d6ccb0cc72f8d0fcac87eb874769192",
    "RvmId": "0x0000000000000000000000000000000000000000",
    "Active": true
  }]
}
```

The health topic is `keccak256("HealthFactorUpdated(address,uint256)")`; topic 1 is the operator padded to 32 bytes. This is an active-subscription snapshot, not proof of callback delivery. RPC method reference: https://dev.reactive.network/rnk-rpc-methods.

Fee gotcha: Forge displayed `0 paid` because the receipt reports a zero effective gas price. The observed operator balance delta minus the 0.25 lREACT funding is **0.075985400000759854 lREACT**, exactly matching gas used times the transaction's nonzero gas price. Do not treat this deployment as free.

## Stage 3: Base callback/vault dry run only

Base chain **84532**, fork block **63790161**, operator nonce **8**, balance **11657126702086166 wei** (0.011657126702086166 ETH).

Simulation used the verified V2 lending and Reactive addresses with `V2_CALLBACK_FUNDING_WEI=1000000000000000` (0.001 ETH). Public values were passed only through the tool process environment; `.env` was not edited.

```powershell
$env:DEPLOYER_ADDRESS = '0x9fBd7E89deCa5480619518f7cAd793E5c6FAbb53'
$env:V2_LENDING_ADDRESS = '0x6Be88456308d2f3E91407485a4aFCda5f5262b4D'
$env:V2_REACTIVE_ADDRESS = '0xA41A6D130d6CCB0cC72F8D0FCaC87EB874769192'
$env:V2_CALLBACK_FUNDING_WEI = '1000000000000000'
& "$env:USERPROFILE\.foundry\bin\forge.exe" script script/DeployV2.s.sol:DeployV2 --sig 'deployCallback()' --rpc-url https://sepolia.base.org --sender 0x9fBd7E89deCa5480619518f7cAd793E5c6FAbb53 --fork-block-number 63790161
```

Observed exit 0:

```text
Script ran successfully.
Chain 84532
Estimated gas price: 0.010505 gwei
Estimated total gas used for script: 2587462
Estimated amount required: 0.00002718128831 ETH
SIMULATION COMPLETE.
```

Budget **0.00102718128831 ETH** for funding plus the displayed gas estimate, with headroom for Base L1 fees and changing gas prices. The snapshot balance exceeds this budget and the later 0.001 ETH collateral + 0.0006 ETH protection reserve allocation. This stage creates the callback and its separate collateral vault, grants the callback's lending-token allowance, and leaves protection Off. It does not wire the Reactive recipient or lending vault, fund collateral reserves, or prepare a borrowing position.

No wallet flag, signature, or broadcast was used in the simulation. No dry-run callback/vault address was saved as a deployment.

## Stage 3: verified Base callback/vault deployment

Operator approved and privately signed this stage. Public RPC verification, without reading sensitive cache files:

| Field | Verified value |
| --- | --- |
| Chain ID | 84532 |
| Transaction | `0x6d2949801feb43b440369fc10128e190ff892ff2dcdf4683c2baea3a3680a901` |
| Receipt status | `0x1` |
| Deployment block | 63806046 |
| Block hash | `0x83fa393e2be147c01e3edf533ecca86e4d7bc9e5242a24cf7743e0969be2481d` |
| Sender | `0x9fBd7E89deCa5480619518f7cAd793E5c6FAbb53` |
| Sender nonce | 8 |
| Recipient / value | Contract creation / 0.001 ETH |
| V2 callback | `0xAa8d06A329fc6c4E5277d32ba7E735Cb482D08cA` |
| V2 collateral vault (`collateralReserve()`) | `0x45DD2Dc842CDB84743626FB20258AF06fD65E3d8` |
| Gas used | 1,990,356 |
| Effective gas price | 6,002,906 wei |
| L2 execution fee | 11,947,919,974,536 wei |
| Receipt L1 fee | 98,307,866,697,856 wei |
| Combined L1 + L2 fee | 0.000110255786672392 ETH |

Checks at Base block **63806333**:

- Creation input exactly matches the local `RetiveCallbackV2` bytecode and ABI-encoded `(Base proxy, V2 Reactive, V2 lending, operator)` constructor arguments.
- Callback runtime exists (6,505 bytes); vault runtime exists (2,003 bytes).
- `_CALLBACK_SENDER()` is `0xA41A6D130d6CCB0cC72F8D0FCaC87EB874769192`; `_SERVICE_PROVIDER()` is `0x476F44b11F5C942c58f4c8E3d0300E5710743585`.
- Callback lending/token match the verified V2 Base deployments. Callback and vault protected user both match the operator. Vault `callback()` points to this callback, and vault `lending()` matches V2 lending.
- Action is **0 / Off**, recovery is false, and configuration block is 63806046. Threshold is 1.30 and target health is 2.00. Caps are 0.25 rUSD / 0.00025 ETH.
- Callback gas balance is exactly 0.001 ETH, and callback proxy fee debt is zero.
- Tracked rUSD reserve, callback token balance, vault tracked/native balances, and depletion nonce are all zero. User lending position is `(0, 0)`.
- Token allowance from callback to lending is `type(uint256).max`, also recorded in the receipt's Approval event.
- Lending `collateralVault()` is still zero, awaiting stage 5.
- Operator balance is `10546870915413774` wei (0.010546870915413774 ETH).

The actual Base fee exceeded the earlier displayed deployment-gas estimate because of the additional L1 fee. Funding remains separate from fees. No protective spending has occurred.

## Stage 4: Lasna callback wiring dry run only

Lasna chain **5318007**, fork block **9284834**, operator nonce **3**, balance **497098899998420989 wei** (0.497098899998420989 lREACT). Reactive `callback()` was confirmed zero before simulation.

```powershell
$env:DEPLOYER_ADDRESS = '0x9fBd7E89deCa5480619518f7cAd793E5c6FAbb53'
$env:V2_LENDING_ADDRESS = '0x6Be88456308d2f3E91407485a4aFCda5f5262b4D'
$env:V2_REACTIVE_ADDRESS = '0xA41A6D130d6CCB0cC72F8D0FCaC87EB874769192'
$env:V2_CALLBACK_ADDRESS = '0xAa8d06A329fc6c4E5277d32ba7E735Cb482D08cA'
& "$env:USERPROFILE\.foundry\bin\forge.exe" script script/DeployV2.s.sol:DeployV2 --sig 'wireReactive()' --rpc-url https://lasna-rpc.rnk.dev/ --sender 0x9fBd7E89deCa5480619518f7cAd793E5c6FAbb53 --fork-block-number 9284834
```

Observed exit 0:

```text
Script ran successfully.
Chain 5318007
Estimated gas price: 175.001135751 gwei
Estimated total gas used for script: 66259
Estimated amount required: 0.011595400253725509 ETH
SIMULATION COMPLETE.
```

The native fee unit is **lREACT**, despite Forge's ETH label. This is a zero-value call to `V2 Reactive.setCallback(V2 callback)`, with only transaction gas to pay. The setter is one-time: verify addresses before signing. The snapshot balance exceeds the estimate. No wallet flags, signature, or broadcast were used; `.env` was not modified.

## Stage 4: verified Lasna callback wiring

Operator approved and privately signed the one-time recipient setting.

| Field | Verified value |
| --- | --- |
| Chain ID | 5318007 |
| Transaction | `0xf38c5143f491a534ce5afd05c07d21aa6bbc09f3b95779463c5cc16916f9afe6` |
| Receipt status | `0x1` |
| Block | 9291126 |
| Block hash | `0x473ae20c2a2f885d62cab3ed3091ecc3699d7c255553a33553997244718f5d15` |
| Sender | `0x9fBd7E89deCa5480619518f7cAd793E5c6FAbb53` |
| Sender nonce / value | 3 / 0 wei |
| Transaction recipient | `0xA41A6D130d6CCB0cC72F8D0FCaC87EB874769192` (V2 Reactive) |
| Configured callback | `0xAa8d06A329fc6c4E5277d32ba7E735Cb482D08cA` |
| Gas used | 45,306 |
| Transaction gas price | 100,000,000,001 wei |
| Operator balance before block | 497098899998420989 wei |
| Operator balance after block | 492568299998375683 wei |
| Observed balance delta | 4530600000045306 wei (0.004530600000045306 lREACT) |

RPC transaction calldata exactly matches `setCallback(address)` with the verified V2 callback. The receipt contains the matching `CallbackConfigured(address indexed callback)` event from V2 Reactive. At Lasna block **9291254**, `callback()` equals the expected address, Reactive balance remains 0.25 lREACT, and system fee debt is zero. The receipt again reports zero effective gas price; the balance delta matches gas used times the transaction gas price, not Forge's zero-paid display.

Verification correction: an initial read-only check looked for the callback address in event data and failed. The source declares it **indexed**, so it belongs in `topics[1]`; `data` is empty. The corrected topic-based check passed. No chain transaction or application code was changed by this correction.

## Stage 5: Base vault wiring dry run only

Base chain **84532**, fork block **63841874**, operator nonce **9**, balance **10546870915413774 wei** (0.010546870915413774 ETH). Lending `collateralVault()` remains zero. Callback `collateralReserve()` is the verified vault `0x45DD2Dc842CDB84743626FB20258AF06fD65E3d8`; protection remains Off.

Using the verified public deployer/lending/Reactive/callback process environment values from stage 4:

```powershell
& "$env:USERPROFILE\.foundry\bin\forge.exe" script script/DeployV2.s.sol:DeployV2 --sig 'wireCollateralVault()' --rpc-url https://sepolia.base.org --sender 0x9fBd7E89deCa5480619518f7cAd793E5c6FAbb53 --fork-block-number 63841874
```

Observed exit 0:

```text
Script ran successfully.
Chain 84532
Estimated gas price: 0.011 gwei
Estimated total gas used for script: 70132
Estimated amount required: 0.000000771452 ETH
SIMULATION COMPLETE.
```

This is a zero-value call to V2 lending's one-time `setCollateralVault(address)` setter. The script obtains the vault address from the verified callback getter. Budget the displayed gas estimate plus Base L1 fees and changing gas prices. No wallet flags, signature, broadcast, or `.env` edit were used.

## Stage 5: verified Base vault wiring

| Field | Verified value |
| --- | --- |
| Chain ID | 84532 |
| Transaction | `0x78e33ac86332d7df3312a6d6a999155b380b5c0511d2ee37c77be1eccd94724c` |
| Receipt status | `0x1` |
| Block | 63944607 |
| Block hash | `0xa4dd33df9f517363025edbe3872e391345335436109c1856c75b7cc348dd871f` |
| Sender | `0x9fBd7E89deCa5480619518f7cAd793E5c6FAbb53` |
| Nonce / value | 9 / 0 wei |
| Transaction recipient | `0x6Be88456308d2f3E91407485a4aFCda5f5262b4D` (V2 lending) |
| Authorized vault | `0x45DD2Dc842CDB84743626FB20258AF06fD65E3d8` |
| Gas used / effective gas price | 47,954 / 6,007,271 wei |
| L2 execution fee | 288,072,673,534 wei |
| Receipt L1 fee | 6,067,365,073 wei |
| Combined L1 + L2 fee | 0.000000294140038607 ETH |

Transaction calldata exactly matches `setCollateralVault(address)` with the verified callback vault. The successful receipt contains the matching indexed `CollateralVaultConfigured` event. At Base block **63945015**, the lending getter matches this vault, action is Off, and the position is still `(0, 0)`. Operator balance is `10546576775375167` wei (0.010546576775375167 ETH).

## Stage 6: position preparation dry run only

Readiness checks:

- Base block **63945167**: operator nonce 10, callback native balance 0.001 ETH, callback proxy fee debt zero.
- Lasna block **9310248**: Reactive native balance 0.25 lREACT, system fee debt zero, and callback recipient matches verified Base callback.
- Fresh `rnk_getFilters` response, version **16025**: exact V2 lending/user/health filter `0x26855d2273bd3b0dfa71169dcffc5bca` remains active.
- The preparation script's fresh-position, $2,000 price, vault wiring, Off mode, and empty-reserve checks all passed in simulation.

Using the verified public process environment values from stage 4:

```powershell
& "$env:USERPROFILE\.foundry\bin\forge.exe" script script/DeployV2.s.sol:DeployV2 --sig 'preparePosition()' --rpc-url https://sepolia.base.org --sender 0x9fBd7E89deCa5480619518f7cAd793E5c6FAbb53 --fork-block-number 63945167
```

Observed exit 0:

```text
Script ran successfully.
Health factor 1600000000000000000
Top-up reserve wei 600000000000000
Chain 84532
Estimated gas price: 0.011 gwei
Estimated total gas used for script: 436881
Estimated amount required: 0.000004805691 ETH
SIMULATION COMPLETE.
```

This stage is **five separate Base transactions**, not an atomic bundle:

1. Deposit 0.001 ETH into V2 lending as the operator's collateral.
2. Borrow 1 rUSD from V2 lending.
3. Approve the V2 callback for exactly 0.5 rUSD.
4. Fund its tracked repayment reserve with 0.5 rUSD.
5. Fund the separate collateral vault with 0.0006 ETH.

Expected final state: collateral 0.001 ETH, debt 1 rUSD, HF 1.60, tracked rUSD reserve 0.5, vault reserve 0.0006 ETH, and action Off. Half the borrowed rUSD remains in the operator wallet; these are mock tokens with no monetary value.

Budget **0.0016 ETH** transferred into collateral/reserve plus the displayed **0.000004805691 ETH** gas estimate, Base L1 fees, and changing gas prices. The snapshot operator balance exceeds this allocation. Deposit and borrow emit subscribed health events: even while Off, live Lasna reactions and skipped Base callbacks may consume existing execution funding. The Base-only simulation does not demonstrate those cross-chain deliveries or their fees.

No wallet flags, signatures, broadcasts, or `.env` edits were used by the agent. The dry run is not evidence that the live position or reserves are funded.

## Stage 6: verified preparation and Disabled callback delivery

All five successful transactions are in Base block **64136440**, block hash `0x2e3939febdbc43543cd89f0148120ad841b58dc8a9baedf757ce6418af65872e`, sent by the operator. Recipient, calldata, value, nonce, and receipt status were checked against the intended action, not the order printed by Forge.

| Nonce | Action | Transaction | ETH value |
| --- | --- | --- | --- |
| 10 | Deposit into V2 lending | `0x4ecc0163c08fa7b64795b959c2a317e73321ed459a309b1c70d0e2fa60b6401b` | 0.001 |
| 11 | Borrow 1 rUSD | `0x92b45e4757c45c865d631723a7c9dd884229525b330433d627bb13f23cfb124b` | 0 |
| 12 | Approve callback for 0.5 rUSD | `0xa114d7118d1c41ee4a421a7a820eeda1409ea1f5263249113e17189dfb5ba82c` | 0 |
| 13 | Fund repayment reserve, 0.5 rUSD | `0x2713edd51084dbdc5121743b4587f1fe7aef5f215aaedc7bdbfce36e39efe322` | 0 |
| 14 | Fund collateral vault | `0x47a540e3f8f1c2b453bf6dd79c1357229705ce22622a64a43dbfbdd94cb65ea3` | 0.0006 |

Total gas: 316,297 at 6,000,000 wei. L2 fees total 0.000001897782 ETH; each receipt reports L1 fee 19,484,445,480 wei. Combined preparation transaction fees: **0.000001995204227400 ETH**, excluding subsequent callback fees.

State at Base block **64136828**:

| Read | Verified value |
| --- | --- |
| Collateral | 0.001 ETH |
| Debt | 1 rUSD |
| Price / health | $2,000 / 1.60 |
| Action / recovery | Off / false |
| Tracked repayment reserve / callback rUSD balance | 0.5 / 0.5 rUSD |
| Vault tracked reserve / native balance | 0.0006 / 0.0006 ETH |
| Operator rUSD balance | 0.5 rUSD |
| Callback execution balance | 0.000998253151600000 ETH |
| Callback proxy fee debt | 0 |
| Operator native balance / nonce | 0.008944581571147767 ETH / 15 |

### Preparation cross-chain evidence (no spending)

Both source health events have corresponding successful Lasna reaction receipts in block **9345521** and successful Base proxy-delivery receipts. Event IDs were independently recomputed from `(chainId, lending, source block hash, source transaction hash, log index)` and match both `ProtectionRequested` and `ProtectionSkipped`. Callback transaction inputs target V2 callback through the real Base proxy, include the authorized V2 Reactive sender and source block 64136440. `processed(eventId)` is true for both at the Base snapshot.

| Link | Deposit event | Borrow event |
| --- | --- | --- |
| Source transaction | `0x4ecc0163c08fa7b64795b959c2a317e73321ed459a309b1c70d0e2fa60b6401b` | `0x92b45e4757c45c865d631723a7c9dd884229525b330433d627bb13f23cfb124b` |
| Source log index | 1 | 3 |
| Event ID | `0x3e3093499f0331bac277d117d81257ce78e996b4ec0eb2147af5c06544ffdf8e` | `0x8f24f73213ed7e0c6ec17c066b10fe80beba17f33f391d61c1af53f999bb022b` |
| Lasna reaction | `0xd7200bfad4d898e7735b2c5d4ebcddb043bf857150990f9f2739568743a514f7` | `0x329bb40f1e7bad7b27dcccfe40c8572ec83596c1d2057b2679cba3d0f36642eb` |
| Base callback | `0x42669f921f3a284c5faf19a4b6cc488991115fad7f8b00bd8df42b139b3067ef` | `0x83935dc57c13591f4d389760965aa51a3f34f1da77e3ee599f9b0f940c0223b7` |
| Callback block | 64136449 | 64136450 |
| Result | `ProtectionSkipped`, reason 1 / Disabled | `ProtectionSkipped`, reason 1 / Disabled |

At Lasna block **9345664**, Reactive native balance is **0.2198718 lREACT** and system fee debt is zero. This is proof of live transport and correct Off handling, **not** proof of protective spending or recovery to 2.00. Neither preparation callback changed protection reserves.

Operational corrections: Forge's printed transaction order was not nonce order; always map by RPC calldata and nonce. A Lasna log query spanning 35,386 blocks was rejected with a 30,000-block range limit; splitting it into ranges of at most 30,000 succeeded. Base queries used at most 200 blocks. No transaction was sent during verification.

## Stage 7: enable TopUp dry run only

At Base fork block **64137223**, with verified public deployer/lending/Reactive/callback environment values:

```powershell
& "$env:USERPROFILE\.foundry\bin\forge.exe" script script/DeployV2.s.sol:DeployV2 --sig 'enableTopUp()' --rpc-url https://sepolia.base.org --sender 0x9fBd7E89deCa5480619518f7cAd793E5c6FAbb53 --fork-block-number 64137223
```

Observed exit 0:

```text
Script ran successfully.
Chain 84532
Estimated gas price: 0.011 gwei
Estimated total gas used for script: 87799
Estimated amount required: 0.000000965789 ETH
SIMULATION COMPLETE.
```

No wallet flags, signatures, broadcasts, or `.env` edits were used. The live action remains Off. This stage calls `setAction(2)`, authorizing ETH top-up spending on qualifying future callbacks, with a 0.00025 ETH per-callback cap and target 2.00. It transfers no ETH beyond transaction fees itself and does not change the mock price. The per-callback cap is not a per-cycle cap; a recovery cycle can consume the selected reserve. rUSD is not a fallback.

## Stage 7: verified TopUp enablement

| Field | Verified value |
| --- | --- |
| Chain ID | 84532 |
| Transaction | `0x2f8b7d89f12bb148320b4a7830d74d7ec2509529c7386f700dc454967883a63d` |
| Receipt status | `0x1` |
| Block / configuration block | 66781375 |
| Block hash | `0x22fe5edc2618115db0cc1e05c14fc5bc91f00fd48672c9aa3e1b5dc34a3dfa5f` |
| Sender | `0x9fBd7E89deCa5480619518f7cAd793E5c6FAbb53` |
| Recipient | `0xAa8d06A329fc6c4E5277d32ba7E735Cb482D08cA` |
| Nonce / value | 15 / 0 wei |
| Calldata | `setAction(2)` |
| Gas used / effective gas price | 60,034 / 6,000,000 wei |
| L2 fee / L1 fee | 360,204,000,000 / 28,041 wei |
| Combined fee | 0.000000360204028041 ETH |

The receipt contains the matching `ActionChanged(2, 66781375)` event. At Base block **66781724**, action is **2 / TopUp**, recovery is false, price remains $2,000, collateral is 0.001 ETH, debt is 1 rUSD, and HF is 1.60. Repayment reserve remains 0.5 rUSD and vault reserve 0.0006 ETH. Callback gas balance is 0.0009982531516 ETH, proxy debt is zero, and operator balance is 0.008944221367119726 ETH.

At Lasna block **9833120**, Reactive balance remains 0.2198718 lREACT, system debt is zero, and callback recipient matches the verified Base callback. `rnk_getFilters`, version **23102**, confirms the exact lending/user/health subscription `0x26855d2273bd3b0dfa71169dcffc5bca` is active.

## Stage 8: price-drop trigger dry run only

Base fork block **66781724** is later than configuration block **66781375**. Using the verified public deployer/lending/Reactive/callback process environment:

```powershell
& "$env:USERPROFILE\.foundry\bin\forge.exe" script script/DeployV2.s.sol:DeployV2 --sig 'triggerPriceDrop()' --rpc-url https://sepolia.base.org --sender 0x9fBd7E89deCa5480619518f7cAd793E5c6FAbb53 --fork-block-number 66781724
```

Observed exit 0:

```text
Script ran successfully.
Chain 84532
Estimated gas price: 0.011 gwei
Estimated total gas used for script: 48727
Estimated amount required: 0.000000535997 ETH
SIMULATION COMPLETE.
```

No wallet flags, signatures, broadcasts, or `.env` edits were used by the agent. This Base-only simulation validates the trigger, **not** the asynchronous recovery cascade.

The live trigger is one zero-value `simulatePriceDrop(operator, 1625e18)` call to V2 lending, lowering the mock price from $2,000 to $1,625 and HF from 1.60 to 1.30. It intentionally starts autonomous protective spending through Reactive and the Base proxy. Expected TopUp spends are 250000000000000, 250000000000000, and 38461538461539 wei, totaling **0.000538461538461539 ETH** from the vault. Expected final collateral is 0.001538461538461539 ETH, debt remains 1 rUSD, vault remains 0.000061538461538461 ETH, rUSD reserve remains 0.5, and health reaches at least 2.00. A final healthy event may incur a skipped callback fee. These outcomes are predictions until receipts and final state are verified.

Budget trigger gas plus Base L1 fees; subsequent reactions and callbacks consume the existing separate execution funding. Preserve the trigger receipt and all reaction/callback receipts. If the cascade stalls, inspect actual state and fees rather than blindly retriggering or manually calling protection.

## Stage 8: verified live recovery

Operator-approved trigger: `0xbf5413aa9cea636fd692ee3acebf99cfb7b530a2bdf0512a850c64f32d5fe79c`, Base block **66786587**, sender nonce **16**, status **0x1**. Calldata, recipient, sender, and zero transaction value match the intended price-drop call.

The full cycle is verified in [V2-RECOVERY-PROOF.md](V2-RECOVERY-PROOF.md), with exact hashes, independently recomputed event IDs, decoded receipt evidence, historical state checkpoints, fees, and timestamps in [v2-top-up-proof.json](v2-top-up-proof.json).

- Four successful Lasna reactions matched four successful authenticated Base callback deliveries.
- Three TopUp amounts: **250000000000000**, **250000000000000**, **38461538461539** wei, with matching vault/lending logs.
- HF: **1.30 → 1.625 → 1.95 → 2.0000000000000007**.
- Final collateral: **1538461538461539 wei**; debt unchanged at **1e18**; repayment reserve unchanged at **0.5e18**; vault reserve/native balance **61538461538461 wei**.
- Recovery inactive after the final spend; terminal Healthy skip did not spend. TopUp mode remains enabled for future qualifying events.
- Both fee debts zero at verification snapshots. Callback gas balance **0.0009929627236 ETH**; Reactive gas balance **0.1596154 lREACT**.
- Observed trigger-to-final-spend interval: **3.8 seconds** from Base RPC millisecond block timestamps, **4 seconds** using whole-second timestamps; not a latency guarantee.

## Submission handoff

No additional chain transaction is needed to prove this V2 TopUp cycle. Do not rerun preparation or the trigger on this used fixture. Frontend Live now defaults to verified V2, with activation checks in [frontend verification](../../frontend/README.md). Remaining: prepare the public repository, demo video, and DoraHacks submission. Publishing and external submission need operator confirmation. Separate fresh-fixture V2 Repay proof is deferred; historical V1 repayment evidence remains separate.
