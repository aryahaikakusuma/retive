# Retive

Autonomous lending-position protection across Base Sepolia and Reactive Lasna. This repository separates the frontend from the smart contracts.

```text
frontend/    React + Vite Home, Dashboard, Docs, demo, and read-only Live mode
contracts/   Foundry contracts, scripts, tests, and deployment documentation
```

## Frontend

Requires Node.js 22.12+ (or Node.js 20.19+) and npm.

```sh
cd frontend
npm ci
npm run dev
```

Open the local URL printed by Vite. Other commands:

```sh
npm test
npm run build
npm run preview
```

Routes: `/` introduces Retive, `/dashboard` provides Demo and Live modes, and `/docs` explains the mechanism, funding, deployment, and limitations. Production hosting must rewrite application routes to `frontend/dist/index.html` while serving static assets normally.

**Demo** is the test market, ETH / rUSD. It is a deterministic loop, not a lending product. The screen reads Account, Policy, Reserve, then Status. It simulates ETH falling from $2,000 to $1,625: health 1.60 → 1.30 starts a capped recovery cycle targeting 2.00. Auto repay spends 0.25 then 0.10 rUSD; Auto top-up adds up to 0.00025 ETH per callback without changing debt. The sample 0.0005 ETH reserve exhausts at 1.95; use Deposit funds before starting to add at least 0.000039 ETH and reach 2.00 in three spending callbacks. Funding is simulated, not a wallet transfer. Off skips spending, not on-chain fees. Reset restores sample balances. Status advances once per capped step, not at real network speed. Navigation preserves the simulation; switching modes resets it.

**Live** uses wagmi for installed browser-wallet connection, viem for contract reads, and TanStack Query for polling. A connected wallet on Base Sepolia is required. Inside Live, choose Test market or Aave. Aave is the default and reads `getUserAccountData` on the Aave V3 Pool `0x8bAB6d1b75f19e9eD9fCe8b9BD338844fF79aE27` (chain 84532). Base-currency amounts are 8-decimal USD. A zero-debt account is “No debt” and cannot be protected. Aave has no Retive policy or reserve. Test market reads stay pinned to Base Sepolia, and the guard's native balance to Reactive Lasna. Callback reserve/configuration is attributed only to its on-chain `protectedUser`. Missing positions, wrong networks, failed reads, unrelated wallets, and empty reserves have explicit states. No demo values are substituted for failed reads.

**Live remains read-only:** no signing, deposits, approvals, reserve funding, or protection-setting transactions. The visible Live Deposit funds button is disabled with an explanation. WalletConnect QR pairing is not included. Live defaults to the isolated, verified V2 deployment; V1 addresses and proof remain preserved separately. Wiring, position/reserve funding, and two Disabled preparation callbacks are verified. V2 TopUp recovery is live-verified: HF 1.30 → ≥2.00 through three capped spends with unchanged debt, followed by a Healthy skip. See [V2 recovery proof](contracts/docs/V2-RECOVERY-PROOF.md). Live event indexing and subscription-health verification are not implemented. Docs links all nine historical V2 recovery receipts. Neither V1 nor V2 historical proof is a continuously measured latency. Contract reads alone do not prove successful end-to-end protection.

The design preserves the CSS/SVG blue silk folds and existing wallet pill. It includes sticky centered route navigation with full mode controls at the top, an explicit two-row layout on narrow screens, and a compact glass links-and-wallet bar after scrolling, official network and wallet-provided logos, reduced-motion support, and an anchored non-modal wallet dropdown. Simulation/reset sits beside the Dashboard heading. Safety controls sit above the monitor; Demo activity below it shows active-logo loading and an outcome notice. Silk folds flow slowly, Home sections fade-slide into view, and localized blue liquid shapes float behind the closing headline. A footer toggle pauses decorative motion; reduced motion and off-screen/background pausing are supported without another animation library. Inter loads from Google Fonts with system fallbacks. [Frontend implementation and verification notes](frontend/README.md) · [Design reference](DESIGN.md).

## Contracts

Run all Foundry commands from `contracts/`:

```powershell
cd contracts
$env:Path = "$env:USERPROFILE\.foundry\bin;$env:Path"
forge test -vv
forge fmt --check
forge build --sizes
```

[Contract setup and deployment guide](contracts/README.md) · [V1 deployment proof](contracts/docs/TRANSACTION-PROOFS.md) · [V2 top-up stages and funding](contracts/docs/V2-TOP-UP.md)

The existing `.env`, dependencies, deployment receipts, and compiler artifacts now live inside `contracts/` and remain Git-ignored. Do not use the root as the working directory for deployment scripts. This revision adds locally tested V2 contracts and funding previews. V2 deployments, wiring, position/reserve funding, and two Disabled preparation callbacks are verified; TopUp recovery is live-verified with three capped spends and a terminal Healthy skip. See [V2 recovery proof](contracts/docs/V2-RECOVERY-PROOF.md). See [V2 deployment evidence](contracts/docs/V2-DEPLOYMENT-PROOFS.md). V1 deployment proof remains separate.
