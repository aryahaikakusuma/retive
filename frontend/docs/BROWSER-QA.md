# Recovery browser verification

Date: 2026-11-23. Tested the running local app at `http://127.0.0.1:5173/dashboard` using an isolated agent-browser Chromium session, `retive-recovery-qa`. No wallet connection, signature, RPC protection transaction, or contract deployment was performed. These are mounted frontend checks, not live cross-chain proof.

## Functional results

| Check | Observed result |
| --- | --- |
| Funding validation | Empty, zero, negative, over-wallet (`0.006` ETH), excessive precision (`0.0000001`), exponent notation, and `NaN` rejected; reserve unchanged |
| Cancel / Escape | Valid unsubmitted amount discarded, modal closes, reserve unchanged, focus returns to Deposit funds |
| Modal keyboard behavior | Native Tab/Shift+Tab do not focus background page controls; cycling can move to browser chrome, represented by body focus |
| Successful deposit | Adding 0.0001 ETH increases only reserve from 0.0005 to 0.0006; wallet available becomes 0.0049 ETH; collateral stays 0.001 ETH, health 1.60; dialog closes, focus returns, explicit no-transaction notice |
| Funded top-up | Mounted timers show health 1.60 → 1.30 → 1.63 → 1.95 → 2.00; 1.63 is the displayed rounding of 1.625. Three spending callbacks, debt 1.00 rUSD unchanged, final reserve displayed 0.000061538462 ETH |
| Minimum displayed funding increment | Extra 0.000039 ETH reaches 2.00 in three spending callbacks; final reserve displayed 0.000000538462 ETH |
| Default reserve exhaustion | 0.0005 ETH spends in two steps, stops at 1.95, reserve 0; explicit target-not-reached/no-fallback result and enabled Reset demo |
| Repayment | Health 1.60 → 1.30 → 1.73 → 2.00; two spending callbacks total 0.35 rUSD; final debt 0.65, reserve 0.15, collateral 0.001 ETH |
| Off | Health stops at 1.30, repayment reserve remains 0.5 rUSD, result says spending skipped |
| Running controls | Simulation, strategy selection, funding, and protection toggle disabled while running |
| Reset | Restores initial health and sample reserves, clears completion notice, unlocks controls |
| Demo → Live mid-cycle | After mounting a running cycle, switch to disconnected Live, wait beyond the full cycle duration, return to Demo: initial 1.60/0.5 rUSD state with no completion notice |
| Read-only Live | No Demo result or funding dialog; Deposit funds disabled; disconnected position unavailable; no connection approved |
| Route navigation | Start recovery, navigate to Docs, wait beyond completion, return to Dashboard: correct completed repayment state retained |

## Layout and rendering

Dashboard and open native funding dialog checked at 1440, 960, 540, 390, and 320 CSS pixels wide, with a 900px viewport height. No document horizontal overflow. Reserve/strategy/switch/health controls stayed within horizontal bounds. Dialog, input, and action buttons fit within viewport and dialog bounds without horizontal overflow.

Final screenshot: `recovery-browser-qa.png`, desktop 1440×1000 viewport, funded top-up complete using an extra 0.000039 ETH. Screenshot captured once at the end. See the visual checklist below for inspected content.

Browser error log was empty. Console contained only Vite connection messages and React's development-tools suggestion.

## Limits / observations

- Native dialog initial focus lands on Close, not the amount field. Cancellation focus restoration works. This is a non-blocking polish opportunity; no production code was changed during QA.
- Real wallet extension interaction, connected Live RPC failure states, screen-reader output, full contrast audit, and actual testnet recovery remain unverified in this browser pass.
- Displayed ETH amounts are rounded; contract accounting remains integer wei. Scripted timing is not network latency.
- Automation gotchas: quote `@eN` in PowerShell to avoid splatting; use base64 for browser JavaScript because piped stdin returned null here. Use ASCII-only PowerShell test scripts or explicit UTF-8 BOM to avoid legacy PowerShell misreading Unicode punctuation. Windows native argument forwarding can strip CSS attribute-value quotes; verified structural/semantic selectors avoided this.

## Final visual checklist

Inspected `recovery-browser-qa.png`:

- Full navbar, selected Dashboard route, Demo/Live control, and wallet button visible without overlap.
- Safety panel shows ETH reserve, disabled post-run funding/action controls, trigger 1.30, target 2.00, and unchanged debt 1.00 rUSD.
- Health card clearly displays 2.00, updated collateral, preserved blue silk artwork, and 4,900 ms explicitly marked as scripted rather than a benchmark.
- Timeline/result shows three spending callbacks and unchanged debt; no clipped completion text or overlapping columns.
- Reset action, footer navigation, branding, and testnet boundary remain visible.

No blocking rendering or interaction defect found in this pass. Mobile checks used computed layout bounds rather than additional screenshots.
