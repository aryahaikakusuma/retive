# RETIVE — Demo Video Brief

> Source of truth for the demo video. Every number here is taken from a receipt or a
> deployed contract, not from a mock-up. If a shot needs a number that is not in this
> document, the shot is wrong.

**Product:** Retive — signed protection policy for lending positions
**Chains:** Base Sepolia (84532) + Lasna / Reactive Network (5318007)
**Format:** 16:9, 1080p, 75 seconds, English
**Status of claims:** V1 and V2 are live-proven. Aave is designed, not deployed.

---

## How to use this document

| Section | Give it to |
|---|---|
| 1–2 (Positioning, Problem, Solution) | The scriptwriter / narrator |
| 3–4 (Claims ledger, Numbers) | Everyone. This is the fact gate |
| 5 (Video direction) | The video agent / editor |
| 6 (Claims ledger, repeated as rules) | The final review pass |

If any output contradicts section 3, the output is wrong, not the document.

---

## 1. Positioning

### Rest assured. Your position has a policy.

A lending position does not fail all at once. It fails quietly: the health factor falls
with the price, nobody acts, and the position is liquidated while you sleep.

Retive is the rule you sign instead. Below a health factor you choose, it spends from a
reserve you funded, up to a cap you set, and then it stops. No key. No server. No bot to
trust.

**Retive is not a lending market. It is a signed policy that acts on a position you
already have.**

### Taglines

| Tagline | Verdict |
|---|---|
| Rest assured. Your position has a policy. | **Use this** |
| Your health factor doesn't have to be your problem. | Safe, slightly softer |
| You set the rule. The chain enforces it. | Safe, technical |
| Rest assured, your health factor is safe. | **Do not use.** Absolute promise; a reserve can run out |
| Never get liquidated again. | **Do not use.** False |

---

## 2. Problem and Solution

### The problem

Every lending position has one number that decides whether it lives: the **health factor**.

```
health factor = (collateral × liquidation threshold) / debt
```

It gets worse **without the user doing anything**. The price moves, collateral falls, the
health factor falls. No transaction. No notification. Nothing breaks.

Below 1.00, anyone may liquidate the position — not part of it, all of it, at a discount.

Liquidation is almost never caused by a bad calculation. It is caused by:

- sleeping,
- being on a flight,
- not opening the app for two days,
- seeing the warning and assuming there is still time.

The threshold is a number, not an event. Nothing "happens" until it is too late.

### What exists today, and why it is not enough

| Approach | Why it fails |
|---|---|
| **Run your own bot** | Needs a live server, a stable RPC, and usually **a private key or an unlimited allowance**. One point of failure, and that point holds your money |
| **Keeper network** | Integration work, subscription cost, and still a third party you must trust |
| **Watch it manually** | That is not a solution, that is a job |
| **Do nothing** | Hand the position to the liquidation discount |

What none of them offer: **a spending limit enforced by a contract, with no key and no
server.**

### The solution

Three objects, one action.

| Object | Contents | Decided by |
|---|---|---|
| **Account** | health factor, collateral, debt | Read from the market. Read-only |
| **Policy** | trigger, action, target, cap | The user, in one transaction |
| **Reserve** | spent and remaining | The user, funded into a vault |

One action: **arm** or **pause**.

No collateral deposit. No borrowing. The position already exists in the market you already
use.

### The loop

```
price moves
      ↓
price feed event                  (Base)
      ↓
reactive contract receives        (Lasna / Reactive Network)
      ↓
callback requested                (Base)
      ↓
re-read health factor             ← this is the important part
      ↓
HF < trigger ?  →  spend ≤ cap  →  HF rises  →  check again
HF ≥ trigger ?  →  spend nothing
```

### Four guarantees that separate it from a bot

1. **No key.** The contract cannot withdraw user funds. It can only spend up to the signed
   cap.
2. **The cap is on-chain.** Not in a dashboard, not on a server. The cap is a contract
   parameter.
3. **Recheck on-chain.** The trigger carries a hint, not a value. If the price recovered
   before the callback lands, the contract re-reads and spends nothing. A stale trigger
   cannot cause a wrong spend.
4. **Every action has a receipt.** Not a server log — an on-chain event with the amount,
   health before, and health after.

### Why lending, and not a spot position

Lending is the only primitive with a **continuous, objectively triggerable risk number**.
A spot position has no health factor. A perp has a margin ratio, but that is not what we
built here.

---

## 3. What Is Proven, and What Is Not

Keep this table next to the video editor.

| Claim | Status | Evidence |
|---|---|---|
| Base event → Lasna reaction → Base callback | **Proven live** | V1: 3 receipts |
| Repay improves the health factor | **Proven live (V1)** | 1.20 → 1.60, repaid 0.25 rUSD |
| Collateral top-up improves the health factor | **Proven live (V2)** | 1.30 → 2.00, 3 capped top-ups |
| Stops by itself at the target | **Proven live (V2)** | Terminal Healthy skip |
| The spending cap is enforced | **Proven live (V2)** | 3 spends, none above 0.00025 ETH |
| V2 Repay | **Local only** | No live run |
| Retive reads a real Aave position | **Local / fork only** | Awaiting deploy |
| Retive executes on Aave | **Not yet** | Designed, not deployed |
| 3.8 s latency | **One measurement** | Not an SLA |

**Rule:** the video is built on V1/V2. Aave may only appear as direction, explicitly
labelled.

---

## 4. Demo Numbers

Two runs exist. **Do not mix them in one shot.**

### 4.1 The live V2 proof — use this for the proof segment

| | Value |
|---|---|
| Collateral | 0.001 ETH |
| Opening price | $2,000 |
| Debt | 1.00 rUSD |
| Liquidation threshold | 80% |
| Opening health factor | **1.60** |
| Trigger price | $1,625 (−18.75%) |
| Health factor at trigger | **1.30** |
| Target | **2.00** |
| Reserve before trigger | **0.0006 ETH** |
| Spend 1 | 0.00025 ETH → HF 1.625 |
| Spend 2 | 0.00025 ETH → HF 1.95 |
| Spend 3 | 0.000038461538461539 ETH → HF 2.00 |
| Total spend | 0.000538461538461539 ETH |
| Reserve remaining | 0.000061538461538461 ETH |
| Timing | 850 ms / 3,850 ms / 4,900 ms |
| Receipts | 9, trigger → final spend in 3.8 s |

### 4.2 The interactive demo — default reserve

| | Value |
|---|---|
| Reserve | 0.0005 ETH |
| Outcome | stops at **1.95**, status `Stopped at cap` |
| Repay path | 0.25 + 0.10 rUSD, 0.15 of 0.50 left |

The demo deliberately shows the cap binding. That is a feature, not a failure — the video
should say so if it uses that run.

---

## 5. Video Direction

### 5.1 Format decision

**Never give the UI to a generative video model.** These models destroy small text: the
health factor becomes "1.6O" and the button labels melt. The correct split:

| Part | Source |
|---|---|
| Dashboard, cards, numbers, receipts | **Real screen recording** |
| Price falling, two-chain abstraction, the loop diagram | **AI generated** |
| Text overlays, numbers, labels | **Compositing in an editor**, never from the model |

16:9, 1080p, 75 seconds, English.

### 5.2 Five acts

| Time | Act | What it proves |
|---|---|---|
| 0–8 s | **Hook** | The cause is not a bad decision |
| 8–22 s | **Mechanic** | The health factor decays on its own |
| 22–34 s | **Why the old options fail** | A bot needs keys; you need sleep |
| 34–52 s | **Retive** | Policy + reserve + recheck |
| 52–68 s | **Proof** | Real receipts, 1.30 → 2.00 |
| 68–75 s | **Limits + close** | Honest, then the tagline |

### 5.3 Storyboard

| # | Seconds | Visual | On-screen text (exact) |
|---|---|---|---|
| 1 | 0–4 | Black. One large number appears: `1.60` | `1.60` |
| 2 | 4–8 | The number falls: `1.42` → `1.31` → `1.30` | `1.30` (red) |
| 3 | 8–14 | A smooth ETH price decline | `−18.75%` |
| 4 | 14–22 | Position card: collateral, debt, HF | `Collateral $2.00` / `Debt 1.00 rUSD` / `Health factor 1.30` |
| 5 | 22–28 | Bot, key, server icons — each crossed out | `Needs your key` / `Needs uptime` / `Needs trust` |
| 6 | 28–34 | Someone asleep, clock at 03:00 | `Liquidation does not wait` |
| 7 | 34–40 | Three blocks appear in order: Account → Policy → Reserve | `Account` / `Policy` / `Reserve` |
| 8 | 40–46 | The policy line | `Below 1.30 → Add collateral → until 2.00` |
| 9 | 46–52 | Two-chain diagram, arrows both ways | `Base → Lasna → Base` |
| 10 | 52–58 | **Screen recording**: HF 1.30, guard runs, HF climbs | `1.30 → 1.625 → 1.95 → 2.00` |
| 11 | 58–64 | **Screen recording**: reserve row | `0.00054 used of 0.00060 ETH` |
| 12 | 64–68 | **Screen recording**: receipts / event log | `3 actions · 3.8s` |
| 13 | 68–72 | Clean screen, small text | `Test market. No real funds. Aave: designed, not deployed.` |
| 14 | 72–75 | Logo | `Markets move. You don't have to.` |

### 5.4 Voiceover (verbatim, for TTS)

```
A lending position does not fail all at once.
It fails quietly, while the health factor falls and nobody acts.

You could watch it. You could run a bot.
But a bot needs your key, a server that stays up,
and someone to trust.

Retive is the rule you sign instead.

Below one point three zero, add collateral until two point zero zero.
Never more than your cap. No key. No server.

When the price feed moves, a contract on the Reactive Network
wakes a callback on Base. The callback reads the health factor again,
and decides.

It spent three capped amounts. It stopped at two point zero zero.
Every action has a receipt.

This runs on a test market. No real funds are at risk.
Execution on Aave is designed, not deployed.

Markets move. You don't have to.
```

### 5.5 Six clips to record from the app

Record these before touching any AI video tool:

1. Dashboard, **unarmed**, HF 1.60 — hold 3 seconds.
2. Policy panel with trigger 1.30 / target 2.00 — 3 seconds.
3. Reserve row before: `0 of 0.00060 ETH`.
4. Trigger the drop; HF falls to 1.30 — record through the animation.
5. Recovery running: 1.30 → 1.625 → 1.95 → 2.00 — trim to 4 seconds.
6. Reserve row after, plus the action count.

If a shot fails, **do not** replace it with a generated animation. Cut the shot.

### 5.6 Restrictions to paste into the AI video prompt

```
DO NOT:
- Show any number that is not in the provided list.
- Invent dollar savings, profit, APY, or "you would have lost X".
- Show a green "Protected" badge or status.
- Show a real Aave position being rescued.
- Show a person clicking "Deposit" or "Borrow" inside Retive.
- Render UI text with a generative model. Use the provided screen recordings.
- Claim a latency guarantee. 3.8s is one measurement.
- Show real money, real balances, or a real wallet address.

VISUAL LANGUAGE:
- Dark, quiet, low saturation. One accent colour only.
- Numbers are the subject. No stock footage of traders or shouting charts.
- Motion is slow and mechanical, not exciting. The product is calm by design.
```

### 5.7 Three cuts to produce

| Cut | Length | Use |
|---|---|---|
| **Full** | 75 s | Hackathon submission |
| **Short** | 30 s | X / LinkedIn, starting at shot 4 |
| **Loop** | 8 s | Shots 1–2 only: 1.60 falling to 1.30. No words |

---

## 6. Claims Ledger

Four statements must stay identical across Home, Dashboard, Docs, README, and the video.
Each has been wrong at least once.

1. **V2 TopUp is proven.** Three capped top-ups, HF 1.30 → 2.00, debt unchanged, closed by
   a Healthy skip.
2. **V2 Repay is not live-proven.** Local only. Never reuse V1 evidence for V2.
3. **One run is not a guarantee.** 3.8 s is a single measurement.
4. **This is a test market.** Not a lending product, and no real position has been rescued.

And one prohibition: **never print "Protected" as a status.** The states are `Armed`,
`Recovering`, `Recovered`, `Stopped at cap`, `Healthy`.

---

## 7. Verdict

The video is not about AI saving a position. That is a claim you cannot prove and do not
need.

It is about **one number falling on its own, and one policy signed before it happened.**
The proof exists in V2. The direction exists in Aave. The limit is printed on screen.

If the generator produces something more dramatic than that, discard it. Drama is the
signature of invention.
