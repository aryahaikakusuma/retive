# Live proof checklist

Status: **Phase 1 live event → react → callback → repayment loop verified successfully**.

## Verified full loop

1. [Base price drop](https://sepolia.basescan.org/tx/0xed1fb444ae83233806c27b127408642cc01b104d4d58da6dfe3975ac098b6dbc): receipt status `0x1`, price 2,000 → 1,500, health factor 1.2.
2. [Lasna reaction](https://lasna.reactscan.net/tx/0x260faa902b8d2239546aacac24eb9592d040e40e7fa3dbb4345ac79b87d0a163): receipt status `0x1`, delivered to the system contract; `ProtectionRequested` contains the exact origin transaction hash. `CallbackRequest` targets the configured Base callback with a 500,000-gas limit.
3. [Base automatic callback](https://sepolia.basescan.org/tx/0xd8a5868a29c323788e55186369a97cc8fba9bfc01dc99cf64bef12ce7a6c5b28): receipt status `0x1`, submitted by `0xf7e866d726658f6c3f14b8ee537fe268a4d91ddb` to the authorized proxy. Its logs show 0.25 rUSD transferred from callback to lending, `Repaid`, restored health 1.6, and `ProtectionExecuted`.

Matching `eventId` on Lasna and Base: `0x21aa81f16af028fd540fa6bc7adcfe4011c40f56706e0534ce0ee3ea79e9fc21`.

| Measurement | Verified result |
| --- | --- |
| Collateral after protection | 0.001 test ETH, unchanged |
| Debt | 1 → 0.75 rUSD |
| Health factor | 1.6 → 1.2 → 1.6 |
| Repayment reserve | 0.5 → 0.25 rUSD |
| Protocol token balance after repayment | 999,999.25 rUSD |
| Remaining reactive gas balance | 0.2009812 lREACT |
| Remaining callback gas balance | 0.000998982247 test ETH |
| Reactive / callback fee debts | 0 / 0 |
| Origin / callback Base blocks | 61144665 / 61144670 |
| Origin / callback block timestamps | 1795150801 / 1795150802 |
| Observed same-chain timestamp delta | **1 second across 5 Base blocks** |

Timing is one observed block-timestamp measurement with one-second resolution, not a guaranteed latency or sub-second wall-clock benchmark. No manual repayment transaction was used. Machine-readable evidence: [full-loop-proof.json](full-loop-proof.json).

## Deployment and setup history

Setup verified against live Base receipts and transaction calldata (all status `0x1`, block 61124917):

| Setup action | Transaction hash |
| --- | --- |
| Deposit 0.001 ETH | `0x55276dee3558224e6cadd8f7865afc3a9b3f8677d9a4133bbee4cbb0a95d9b67` |
| Borrow 1 rUSD | `0xefb7fcfe9434680ffa3052f0e19e1e75e6b9ebf7ca77ecaf79071c75c30a2a5b` |
| Approve 0.5 rUSD | `0x846764ef147d216f3e0d840f5a5deccd99c961429f074a9f6d5dd7116298ed7f` |
| Fund 0.5 rUSD reserve | `0x9891ec44b9d02a81326bbda3d4a62aa429f4acd80764d7421a1b02eef4fcfe86` |

Pre-trigger live state: collateral 0.001 ETH, debt 1 rUSD, price 2,000, health factor 1.6, tracked/token reserve 0.5 rUSD. Reactive balance 0.2273396 lREACT; callback native balance 0.001 ETH; both fee debts zero; subscription active.

Lasna wiring: [0x9f1e2578bcb2eb5aeb77e2523b2fbd1da90c14b27c2d8624158a5e5bb8b53b02](https://lasna.reactscan.net/tx/0x9f1e2578bcb2eb5aeb77e2523b2fbd1da90c14b27c2d8624158a5e5bb8b53b02). Live receipt status `0x1`; `callback()` now returns `0x4D1F33ab5d87679C203dF1A5eF0463fb48030E2C`.

Callback deployment: [0xdda76df11430530172808dd0be71cf3d75f829e2fefb4429d060ed7eb90ad12f](https://sepolia.basescan.org/tx/0xdda76df11430530172808dd0be71cf3d75f829e2fefb4429d060ed7eb90ad12f). Live RPC receipt status `0x1`; authorized reactive sender, proxy, lending/token, protected user, threshold 1.3, and repayment amount 0.25 rUSD verified. Native balance 0.001 ETH; fee debt zero; token reserve zero until position setup.

Lasna deployment: [0x3a83c0bbc0c2d97ed3df0c377c2733c9e5f0d1d3a707fd3cf73fe777d199b672](https://lasna.reactscan.net/tx/0x3a83c0bbc0c2d97ed3df0c377c2733c9e5f0d1d3a707fd3cf73fe777d199b672). Live RPC receipt status `0x1`; owner/user, Base origin chain, lending address, threshold 1.3, and system provider verified. Contract balance 0.25 lREACT; fee debt zero. `rnk_getFilters` reports the user-specific health-factor subscription active. Recipient was zero at deployment and has since been set by the verified wiring transaction above.

The lending contract on Base and reactive contract on Lasna have the same address because they were created by the same wallet at nonce zero on different chains. They are distinct contracts; always include the chain.

Base lending/token build settings: Solidity 0.8.29, Paris EVM, optimizer enabled with 200 runs. Subsequent deployments use Shanghai after correcting the live-proxy opcode compatibility issue.

Base deployment: [0x70d6d30a286688243a0350c78fb6d207eda171fdd8a68717f1d4d0ebba6dea24](https://sepolia.basescan.org/tx/0x70d6d30a286688243a0350c78fb6d207eda171fdd8a68717f1d4d0ebba6dea24). Live RPC receipt status `0x1`; lending `owner()` matches `0x9fBd7E89deCa5480619518f7cAd793E5c6FAbb53` and `token()` matches the token below.

Do not substitute unit-test transactions or dry-run addresses for live evidence.

| Item | Chain | Address / transaction hash |
| --- | --- | --- |
| MockLendingProtocol | Base Sepolia (84532) | `0x53D8FC64116cC43A2F2e04E4805bD462dC6D0394` |
| MockUSD (created by lending constructor) | Base Sepolia (84532) | `0x6F9981238A8A3715f899931CEb19C9106B15d4Fe` |
| RetiveReactive | Lasna (5318007) | `0x53D8FC64116cC43A2F2e04E4805bD462dC6D0394` |
| RetiveCallback | Base Sepolia (84532) | `0x4D1F33ab5d87679C203dF1A5eF0463fb48030E2C` |
| Origin price-drop transaction | Base Sepolia | `0xed1fb444ae83233806c27b127408642cc01b104d4d58da6dfe3975ac098b6dbc` |
| REACT transaction with ProtectionRequested | Lasna | `0x260faa902b8d2239546aacac24eb9592d040e40e7fa3dbb4345ac79b87d0a163` |
| Callback with ProtectionExecuted | Base Sepolia | `0xd8a5868a29c323788e55186369a97cc8fba9bfc01dc99cf64bef12ce7a6c5b28` |

Before triggering:

- [x] Both RPC chain IDs and proxy/system bytecode checked (2026-11-20; recheck before deployment).
- [x] Subscription active, confirmed via live `rnk_getFilters` for the exact reactive contract, origin contract, event topic, and indexed user. Explorer: https://lasna.reactscan.net/.
- [x] Reactive recipient equals callback address.
- [x] Callback sender equals reactive contract address, not wallet address.
- [x] Same user, lending address, and threshold configured on both chains.
- [x] Reactive and callback fee debts both zero; native balances/reserves funded.
- [x] Initial collateral 0.001 ETH, debt 1 rUSD, health factor 1.6, reserve 0.5 rUSD.

After triggering:

- [x] Origin receipt contains HealthFactorUpdated(user, 1200000000000000000).
- [x] Reactive receipt contains ProtectionRequested with the origin transaction hash.
- [x] Callback receipt contains ProtectionExecuted with the same eventId.
- [x] Protocol rUSD balance increased by 0.25 rUSD.
- [x] User debt 0.75 rUSD, health factor 1.6, callback reserve 0.25 rUSD.
- [x] Both fee debts remain zero.
- [x] Explorer URLs for the three receipts saved here.

For later latency reporting, subtract the **Base origin block timestamp** from the **Base callback block timestamp**. These are on the same chain. State timestamp resolution and observed block range; do not treat the nominal Base block time as full-loop latency. Lasna block timestamps are supporting evidence, not a shared high-precision clock.
