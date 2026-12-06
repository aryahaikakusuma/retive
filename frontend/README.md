# Retive frontend

From this directory: `npm ci`, then `npm run dev`. Run `npm test` and `npm run build` before shipping changes.

## Routes and source

- `/`: landing page, mechanism summary, reserve explanation, dashboard and Docs links.
- `/dashboard`: separate Demo and read-only Live surfaces, selected in the navbar.
- `/docs`: anchored documentation instead of a How it works modal.
- `src/main.jsx`: providers, router, sticky responsive navigation, mode lifecycle, anchored installed-wallet dropdown.
- `src/Dashboard.jsx`: shared position presentation, demo timeline, independent live queries and state handling.
- `src/Pages.jsx`: Home, Docs, and not-found pages.
- `src/ui.jsx`: reusable icons, official brand assets, uniquely identified SVG silk folds, footer.
- `src/demo.js`: deterministic local state machine; no wallet or RPC dependency.
- `src/live.js`: bigint display helpers, chain/address constants, gating and callback attribution.
- `src/wallet.js`: wagmi injected/EIP-6963 connection and viem read clients/ABIs.
- `src/styles.css`: original visual foundation and preserved silk material.
- `src/pages.css`: multi-page layout and scoped dashboard revisions; loaded after the foundation.
- `src/motion.jsx`, `src/motion.js`, `src/motion.css`: shared visual-motion preference, one-time native entrance animations, visibility observers, and CSS/SVG ambient effects; no animation dependency.

The design reference is repository-root `DESIGN.md`, with `.impeccable/design.json` for component examples and extended tokens. Official asset provenance is in `public/brands/README.md`.

## Mode boundaries

Demo never reads contracts or sends transactions. It starts with 0.001 ETH collateral, 1 rUSD debt, 0.5 rUSD repayment reserve, and 0.0005 ETH collateral reserve. The price drops from $2,000 to $1,625 (health 1.60 → 1.30). At or below 1.30, recovery begins and continues toward 2.00 above the trigger. Auto repay spends up to 0.25 rUSD per callback (0.35 total at this price); Auto top-up adds up to 0.00025 ETH per callback with unchanged debt. Integer calculations mirror contract rounding. The default ETH reserve exhausts at 1.95; at least 0.000039 ETH extra before starting enables three spending callbacks to reach 2.00. Exhaustion has a distinct result, no fallback, and a reset action. Detection/request delays and each 1,050 ms callback step are scripted, not measured latency. Off controls spending only, not on-chain subscriptions or fees. Navigation retains the simulation; switching modes/reset restores sample funds and cancels its timer.

Your safety net exposes Deposit funds beside the selected reserve. Its native dialog validates positive amounts (up to six decimals) against a simulated wallet of 5 rUSD / 0.005 ETH. Deposits increase only the selected reserve, not collateral or debt. It supports cancel/Escape and native modal focus behavior; a success notice explicitly says no wallet transaction was sent. Selection/funding are locked once a run starts. Manual vault-to-collateral allocation and a minimum-reserve policy are not implemented.

Live requires a connected browser wallet on Base Sepolia (84532). Public clients are explicitly pinned to Base Sepolia and Reactive Lasna (5318007), not derived from whichever network happens to be selected in the wallet. No project ID is required. Installed injected wallets are supported; WalletConnect QR pairing is not.

Position and callback reads each use a single block number per snapshot, and are separate queries so a callback failure does not erase a readable lending position. Query keys isolate positions by chain and address. Polling runs every 15 seconds while the Live dashboard is mounted and on the right network (background-tab polling is not enabled). Failed refreshes hide old values rather than presenting them as current. The Base snapshot shows its block number and fetch time.

Callback reserve/threshold/repayment amounts appear as the user's only when `protectedUser()` matches the connected address. The Lasna balance is the Reactive contract's native gas balance, not user collateral or repayment reserves. Connected zero positions, debt-free positions, unrelated wallets, empty reserves, disconnected wallets, wrong networks, loading, and RPC errors have explicit states.

No signatures or write transactions are requested. Connecting does not activate protection or enroll a new wallet. Live Deposit funds is visibly disabled with an explanation. Live defaults to the isolated, verified V2 deployment in `src/live.js`; V1 addresses remain available only as the explicit historical deployment. V2 configuration reads include selected action, collateral-vault reserve, both action caps, recovery target, effective cycle state, and separate callback gas. Cycle state is a Base snapshot, not a delivery guarantee; V1 retains its strictly-below trigger and has no recovery-target claim. Deployment identity isolates caches. Failed vault reads never substitute demo values. Live activity indexing and subscription-health checks remain unavailable; historical V1/V2 proof is not a live latency metric. Docs exposes all nine V2 recovery receipt links from `src/proof.js`; tests compare these and the five deployed addresses against `../contracts/docs/v2-top-up-proof.json`. Reads alone never produce a “guard active” claim.

## Home section scrolling

The mechanism and reserve columns scroll with the page. The left introduction is not sticky, and the reserve paragraphs keep a 16px gap. The dashboard page keeps 36px below its last block, before the footer.

## Dashboard and navigation

- Interface icons and Ethereum use flat white across the website: shared outline SVGs use a white stroke and `.brand-ethereum` uses `brightness(0) invert(1)`. Heika corrected the scope: Base and Reactive retain their original logo colors, along with Retive and wallet-provider logos. Source assets, proportions, status text, badges, button backgrounds, and silk/liquid artwork are unchanged.

- Account, Policy, Reserve, then Status. The silk health card comes first. Demo’s price-drop action sits on that card. Live chooses Test market or Aave inside the page; Aave is the default and is read-only. Navbar and footer both use the full official Retive logo.
- Demo status shows a loading circle only while processing. Processing text takes precedence over completed timing. A polite result notice reports completion or skipped repayment and clears on reset. Pause and reduced motion leave the circle still. Live does not reuse this indicator.
- The navbar stays at the top while scrolling. Page links use their original 12px (11px at ≤760px) size and occupy the centered column of a balanced `1fr auto 1fr` desktop grid. At the top of the page, Demo/Live and wallet controls stay on the right. No Menu hides these controls. At ≤960 CSS pixels, the header uses two explicit rows with centered links below brand/actions. Simulation/reset now sits to the right of the Dashboard heading, stacking below it on narrow screens. Wallet access remains visible; Base Sepolia/Testnet identity is in the footer's rounded outlined badge. At the top, the selected route link uses a translucent glass fill, 12px backdrop blur, and an inset highlight, with opaque fallbacks.
- Past 64px of scroll, the header transitions over 260ms into a centered 360px-wide (viewport-clamped), 60px-high rounded glass rectangle, 12px from the top. Only page links and a wallet icon remain; Retive and Demo/Live return at ≤64px. The compact shell is the only glass layer: the selected link uses an underline and the wallet retains its opaque primary-blue fill. The existing wallet dropdown stays mounted and accessible. Reduced motion disables the transition; reduced transparency/unsupported blur use an opaque fill. A stable-height sticky wrapper prevents page reflow and lets clicks pass through its unused area. Docs anchors and the sticky sidebar account for the header.
- The wallet picker is an anchored, non-modal dropdown: no screen-covering backdrop. It supports Escape, outside pointer/focus dismissal, close-button and completed-connection focus return. Installed EIP-6963 wallets supply their own logo metadata; absent or broken logos use a generic wallet icon, never a fabricated brand. At ≤540px the trigger becomes a 44px icon with its text retained for assistive technology.
- Repeated promotional testnet notices are consolidated into the footer. Demo labels, read-only wallet consent, actionable Live errors, reserve attribution, delivery limitations, and detailed Docs remain explicit.

## Website motion

- The existing silk artwork is retained. SVG front/back folds drift, rotate gently, and scale on 10/12-second loops with larger transform ranges and 12% overscan, alongside 12-second orb round trips. Negative delays start the folds mid-cycle so movement is noticeable immediately. Ambient movement is decorative, not a Live processing signal; health numbers and labels do not loop or rotate.
- Home reveals use the browser's Web Animations API: 520ms, 14px upward travel, with 70ms hero and 80ms mechanism stagger. Reserve columns enter as one group. Only the closing eyebrow/headline enter above two localized, irregular blue-gradient shapes floating on 8/10-second loops with wider travel, negative start offsets, and .52/.42 opacity.
- Dashboard heading, safety, monitor, and activity use 320ms/10px entrances where present at route/mode entry. Later asynchronously mounted Live content stays static. Existing elements are remembered with a WeakSet; polling and Demo phase changes do not restart their entrance. Leaving and revisiting a route allows a fresh entrance.
- The footer's visual-motion toggle persists across navigation until reload. It stops new entrances, cancels current ones, freezes ambient effects in place, and disables the added hover lifts. It does not pause Demo progression, Live reads, navbar/dropdown transitions, or functional processing feedback.
- Ambient loops run only while their own surface intersects the viewport and the document is visible. Missing observer support leaves static decoration. At Heika's request to remove the motion limit, `DEFAULT_MOTION` is now `on`: every fresh load automatically enables motion, including on systems requesting reduced motion. No footer-enablement step is required. Pause/Resume remains available and survives route changes; reloading restores motion-on. The optional `system` preference branch remains in the helper but is not the current default. `html[data-motion-override="true"]` keeps CSS and native animation preferences aligned.
- Entrance targets are visible by default, never hidden while waiting for JavaScript or an observer. Missing/failed animation support leaves readable content. Keyboard focus cancels an active reveal and prevents a pending one. Docs has no content entrances or ambient decoration.

## Hosting

`npm run build` outputs `dist/`. Configure the host to serve `/dashboard`, `/docs`, and unknown application routes from `/index.html`, while serving `/assets/*` and `/brands/*` as normal static files. Vite dev/preview already provides SPA fallback. Do not deploy `.env`, `node_modules`, or the contracts workspace as frontend assets.

## Verification for this revision

### V2 Live activation (2026-12-03)

- `npm test`: 50 passed, 0 failed, including proof/address consistency and default V2 rendering. Demo and V1 regression tests remain passing.
- `npm run build`: passed. Known dependency `use client` warnings and the >500 kB chunk warning remain (687.20 kB minified, 214.84 kB gzip).
- `node scripts/check-dev.mjs`: 50 served modules, 0 failures.
- `node scripts/check-v2-live.mjs`: production read functions passed against public RPCs. Configuration snapshot Base **66800714**: TopUp, target 2.00, idle recovery, ETH vault **61538461538461 wei**, repayment reserve **0.5 rUSD**, callback gas **0.0009929627236 ETH**. Position snapshot Base **66800722**: collateral **1538461538461539 wei**, debt **1 rUSD**, HF **2.0000000000000007**. Lasna balance **0.1596154 lREACT**. Separate snapshots are not atomic across queries/chains.
- Isolated Chromium also ran the production read functions successfully (browser RPC/CORS), checked all nine receipt links, and verified disconnected Live stays read-only with no demo balances. Docs had no horizontal overflow at 320, 390, or 1440px; disconnected Live passed at 320px. Inspected screenshots are in `docs/v2-live-qa/`. Browser page-error log empty. No real wallet was connected; signatures, connected-wallet interaction, and a full accessibility audit were not tested.
- V2 TopUp receipt proof: [verified recovery](../contracts/docs/V2-RECOVERY-PROOF.md). No chain transactions were sent during frontend activation. Historical results remain distinct from current delivery status.

### Earlier verification history

- `npm test` (2026-11-23, recovery target revision): 49 passed, 0 failed. Coverage includes exact-trigger recovery, repeated capped steps, a smaller final top-up, reserve exhaustion at 1.95 without a false target claim, funding validation, reserve conservation, reset/Off behavior, V1/V2 read-only rendering and cycle/target reads, cache isolation, bigint formatting, wallet attribution, Home/Docs markup, navigation, branding, and motion fixtures.
- Motion tests additionally cover one-time observer behavior, focus cancellation, cleanup on pause, missing/failed animation APIs, ambient viewport pausing, and initially visible/decorative SSR markup. Observer and animation APIs are synthetic unit-test fixtures, not browser verification.
- Render tests use Vite SSR and React DOM server with isolated synthetic wallet/query fixtures; they do not automate a browser or approve wallet requests.
- `npm run build` (2026-11-23): passed, exit 0. Vite reports ignored dependency `use client` directives and a 684.92 kB minified application chunk (213.79 kB gzip). These are known build warnings, not runtime verification.
- Icon browser check: the initial white-icon revision passed computed-style checks across all three routes. After Heika's correction, Home's Base and Reactive instances all report `filter: none`, while Ethereum retains `brightness(0) invert(1)`. The production build passes. Retive and wallet-provider images remain excluded; real extension interaction was not repeated.
- Latest served-import check: `48 served modules checked; 0 failures.` Tests retain a separate optimized-dependency cache.
- Prior HTTP smoke checks returned 200 for `/`, `/dashboard`, `/docs`, and all three local brand SVGs on the existing Vite server.
- Read-only RPC smoke check at Base block **61145599** returned 0.001 ETH collateral, 0.75 rUSD debt, mock price $1,500, HF 1.60, and a 0.25 rUSD callback reserve for the configured user. Lasna gas balance was 0.2009812 lREACT. This is a point-in-time snapshot, not proof of the matching protection receipts.
- This revision adds local V2 target-recovery contracts alongside the frontend. Contract verification is recorded in `../contracts/docs/BUILD-NOTES.md`. No V2 deployments or signed transactions were sent. Historical V1 receipts remain the authority for its full-loop proof; local V2 tests are not live proof.
- Recovery browser verification (2026-11-23): funding validation/submission, Cancel/Escape and focus return, reserve-only updates, funded/exhausted/repay/Off cycles, actual repeated timer effects, reset, route preservation, and Demo → Live cancellation passed in isolated Chromium. Dashboard/dialog bounds passed at 320, 390, 540, 960, and 1440px; browser error log empty. One final screenshot inspected. See [browser QA results and limitations](docs/BROWSER-QA.md). Native dialog initially focuses Close rather than Amount; this is non-blocking. No wallet was connected or transaction sent.

## Manual review still required

Open the running app at `http://127.0.0.1:5173` and review Home, Dashboard, and Docs at desktop, 1100px, 961px, 960px, 760px, 540px, and 320px. Check 90% and 100% browser zoom on the 1920×1200 display, accounting for OS scaling and the actual CSS viewport width. Check centered page links, Demo/Live controls at the top, the compact glass state after 64px and restoration when returning up, no layout jump or hidden-focus trap, wallet dropdown behavior while scrolling, the intentional two-row narrow header, the simulation button beside the heading, solid high-contrast status badges, selected-link glass treatment, outlined footer testnet badge and full footer logo, wallet dropdown bounds, safety-before-monitor order, external health heading, left score/right stacked metrics, and preserved silk background. Test enabled/disabled demo runs, active network outlines, completion/skipped alerts, reset, mode changes during a run, Docs anchor offsets, Back navigation, and direct page reloads.

Connect an actual installed wallet, reject and retry connection, switch networks, switch accounts, disconnect, and test with no extension installed. Confirm only the configured user sees its callback reserve. Test unavailable RPCs and background refetches. Check keyboard focus, dropdown Escape/outside-click/Tab dismissal and focus restoration, navbar keyboard order at both layouts, screen-reader announcements, contrast over the moving background, font fallback, and reduced motion. Browser appearance and real extension interaction have not been verified by this session's automated tests.

For website motion, check Home reveals once while scrolling, keyboard Tab into entering sections, the closing headline's contrast at both liquid extremes, and health-card readability through the faster 10/12-second cycles. Test Pause/Resume, navigation while paused, background-tab return, off-screen loops, and live changes to the OS reduced-motion preference. Confirm Live refreshes and Demo progression never replay entrances. With Heika's permission, a Chromium check reproduced `prefers-reduced-motion: reduce` and zero running animations. After clicking Enable, silk/liquid animation clocks and computed transforms advanced, Home triggered five 520ms hero entrances, off-screen silk/liquid surfaces paused, Pause stopped motion, and Resume and route navigation retained the explicit opt-in. The 390px Home viewport had no horizontal overflow. A final 1440×1000 closing-section screenshot showed the blue accents behind legible text, the compact navbar, and the usable footer toggle. The follow-up automatic-motion revision was then verified from fresh Home and Dashboard loads without clicking any motion control, while Chromium still reported system reduced motion. Silk and liquid transforms changed across sampled frames at 10s and 8s durations; the health number retained `transform: none`; Pause left zero running animations and Resume restarted silk. The earlier screenshot predates the increased amplitude. No real-wallet interaction, full-cycle contrast audit, or complete responsive/keyboard audit was performed.

## Gotchas

- Browser route URLs can update before React commits the new page. Wait for the expected `main` class before checking route-specific markup or computed styles; a fixed few animation frames initially sampled the previous page.

- “No motion anywhere” was reproduced with the browser's system reduced-motion preference enabled. The original footer control was disabled, leaving no way to preview motion. The first fix required footer opt-in, but Heika still saw no movement. The approved follow-up starts motion automatically and increases its amplitude/speed. Gate CSS and native preferences consistently; a control that exists only in the footer is not an adequate preview-enablement workflow.
- Run commands against one browser session sequentially. Concurrent diagnostics/viewport commands during this check lost the active page; reopen the local app if the session returns to `about:blank`.
- Native Web Animations API entrances are not stopped by CSS `animation: none`. Keep the shared reduced-motion/visibility cleanup, which explicitly cancels them. Do not add hidden initial CSS to `[data-reveal]`; focus and unsupported-browser fallbacks rely on ordinary visible content.

- Wallet CTA refinement: disconnected Live no longer renders the duplicate connection banner. Keep wrong-network, loading, error, and empty-position notices; retain unavailable values rather than demo data. Wallet access stays in the navbar, including the existing automatic dropdown on selecting disconnected Live.
- The navbar wallet uses primary blue (`#3874f5`, hover `#4c84ff`) in full, phone, and compact states. Do not restore the compact transparent override. Dropdown entrance is a 160ms opacity/4px settle, disabled by the global reduced-motion rule, with no delayed dismissal or focus changes.
- Verification after this refinement: 27 tests passed, production build passed, and `45 served modules checked; 0 failures.` Browser rendering, animation smoothness, and real wallet interaction remain manual checks.

- Hardware resolution is not CSS viewport width: browser zoom, OS scaling, and embedded panes affect media queries. The old ≤1100px Menu hid navigation and Demo/Live at ordinary desktop zoom. The Menu has been removed; controls stay visible at the top at every width, with an explicit two-row layout below 960px. The later approved scroll state intentionally hides brand/mode controls, independently of viewport width.
- Keep the navbar shell height stable during compaction (84px desktop, 126px narrow, 114px phone); changing document height on scroll can shift content and oscillate the threshold. The passive listener updates React only when crossing 64px.
- Position status badges use solid `#153d36` / `#dcfff1` normal and `#503818` / `#ffdfa3` warning fills/text, with 10px corners. Only this health-card badge changes; the Home illustration retains its existing styling.

- Demo floats can produce `1.2000000000000002`; demo tests use a tolerance. Contract arithmetic and balances remain bigint; tiny nonzero balances use a less-than label rather than becoming zero.
- V2 Off disables spending, not requests: the skipped Demo now shows that a callback can arrive and incur fees while both reserves stay untouched. Do not reuse the earlier V1-preview assumption that Off suppresses the network request.
- The timeline's old scripted-timing disclaimer had already been removed before the footer revision. Its stale render assertion was updated to check the retained Demo badge rather than restoring redundant copy.
- Timeline steps may have both `done` and `active` flags. Render active processing text before completed timing/checkmarks; the old precedence hid the processing state on the first two steps.
- Keep the SSR test server's `cacheDir` separate (`node_modules/.vite-tests`) from the dev server's `.vite` cache. Sharing it caused the white-page regression: tests invalidated optimized dependencies while Vite still served old URLs, producing HTTP 504 for React and wallet modules. Restart with `npm run dev -- --force` to repair an already-invalidated cache. Run `node scripts/check-dev.mjs` against a running server before and after `npm test` to verify the full served import graph, not just HTML status.
- Disable dependency discovery in the middleware-only Vite SSR test server. Otherwise closing it after tests can race its unused dependency scan and print a shutdown error.
- Connected SSR fixtures use an isolated wagmi config with `storage: null`. With persistence enabled and `reconnectOnMount: false`, hydration clears synthetic connections; this initially caused two fixture failures. Do not change production wallet gating to accommodate that test-only behavior.
- Historical V1 lending on Base and Reactive on Lasna share an address but are distinct contracts on different chains. V2 uses separate isolated addresses.
- The “No debt” health label explicitly uses the smaller text treatment. A length-only check initially excluded this seven-character label; its render test now checks the class as well as the words.
- Google Fonts is optional; the UI falls back to system sans-serif.
