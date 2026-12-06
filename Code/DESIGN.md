---
name: Retive
description: Fluid-inspired navy Home, Dashboard, and Docs with a preserved blue silk-wave position card.
colors:
  primary: "#3874f5"
  primary-hover: "#4c84ff"
  canvas: "#060913"
  header: "#080c16"
  panel: "#0b101c"
  listener: "#0d1423"
  dialog: "#101827"
  wallet: "#121a29"
  secondary-action: "#162239"
  text: "#f4f6fd"
  text-strong: "#fff"
  text-muted: "#8d9bb4"
  reading-text: "#b0bed3"
  home-body: "#aab9d1"
  nav-text: "#a7b4ca"
  hairline: "rgba(255, 255, 255, 0.075)"
  focus: "#8db5ff"
  healthy-text: "#abf5d9"
  healthy-fill: "#1d826518"
  warning-text: "#ffcf84"
  warning-fill: "#ae713b20"
  recovery-edge: "#80edcb"
  nav-selected: "#ffffff14"
  mode-selected: "#1b2c48"
typography:
  display:
    fontFamily: "Inter, -apple-system, BlinkMacSystemFont, 'Segoe UI', sans-serif"
    fontSize: "92px"
    fontWeight: 550
    lineHeight: 1.2
    letterSpacing: "-0.04em"
  home-headline:
    fontFamily: "Inter, -apple-system, BlinkMacSystemFont, 'Segoe UI', sans-serif"
    fontSize: "clamp(42px, 4.8vw, 66px)"
    fontWeight: 450
    lineHeight: 1.08
    letterSpacing: "-0.04em"
  page-title:
    fontSize: "32px"
    fontWeight: 450
    lineHeight: 1.4
    letterSpacing: "-0.035em"
  docs-title:
    fontSize: "43px"
    fontWeight: 450
    lineHeight: 1.2
    letterSpacing: "-0.035em"
  metric:
    fontSize: "31px"
    fontWeight: 500
    lineHeight: 1.1
    letterSpacing: "-0.7px"
  body:
    fontFamily: "Inter, -apple-system, BlinkMacSystemFont, 'Segoe UI', sans-serif"
    fontSize: "13px"
    fontWeight: 400
  reading:
    fontSize: "14px"
    fontWeight: 400
    lineHeight: 1.9
  navigation:
    fontSize: "12px"
    fontWeight: 400
  button:
    fontSize: "12px"
    fontWeight: 500
  label:
    fontSize: "11px"
    fontWeight: 400
  eyebrow:
    fontSize: "11px"
    fontWeight: 600
    letterSpacing: "1.8px"
rounded:
  badge-small: "4px"
  callout: "10px"
  listener: "12px"
  notice: "16px"
  panel: "19px"
  wallet-dropdown: "20px"
  hero: "24px"
  home-preview: "25px"
  pill: "99px"
  primary-pill: "999px"
spacing:
  tight: "8px"
  control-gap: "9px"
  compact: "12px"
  section-gap: "20px"
  panel-inset: "26px"
  page-inset: "32px"
components:
  button-primary:
    backgroundColor: "{colors.primary}"
    textColor: "{colors.text-strong}"
    typography: "{typography.button}"
    rounded: "{rounded.primary-pill}"
    padding: "13px 21px"
  button-primary-hover:
    backgroundColor: "{colors.primary-hover}"
  button-secondary:
    backgroundColor: "{colors.secondary-action}"
    textColor: "{colors.text}"
    rounded: "{rounded.pill}"
    padding: "10px 14px"
  wallet-trigger:
    backgroundColor: "{colors.primary}"
    textColor: "{colors.text-strong}"
    rounded: "{rounded.pill}"
    padding: "11px 17px"
  navigation-active:
    typography: "{typography.navigation}"
    backgroundColor: "{colors.nav-selected}"
    textColor: "{colors.text-strong}"
    rounded: "{rounded.pill}"
    padding: "10px 15px"
  mode-selected:
    backgroundColor: "{colors.mode-selected}"
    textColor: "{colors.text-strong}"
    typography: "{typography.label}"
    rounded: "{rounded.pill}"
    padding: "7px 12px"
  status-healthy:
    backgroundColor: "{colors.healthy-fill}"
    textColor: "{colors.healthy-text}"
    typography: "{typography.label}"
    rounded: "{rounded.pill}"
    padding: "5px 8px"
  panel-protection:
    backgroundColor: "{colors.panel}"
    textColor: "{colors.text}"
    rounded: "{rounded.panel}"
  docs-callout:
    backgroundColor: "{colors.listener}"
    textColor: "{colors.reading-text}"
    padding: "18px 20px"
---

# Design System: Retive

## Overview

**Creative North Star: Institutional Dark Minimalism.**

The established Fluid-inspired direction remains authoritative: near-black navy, quiet controls, and an expressive blue silk-wave focal surface. Heika explicitly approved preserving the health-factor background and wallet-button appearance. This revision extends that identity to three routes without inventing a new visual direction.

**Surface roles:** Home persuades through a short product explanation and illustrative position; Dashboard operates through precise state labels and numbers; Docs supports reading through anchors, whitespace, rules, and plain explanations.

**Scope and source:** this repository-root reference applies to `frontend/`, not the contracts. It describes the implementation on 2026-11-20 in `src/main.jsx`, `src/Dashboard.jsx`, `src/Pages.jsx`, `src/ui.jsx`, `src/styles.css`, and `src/pages.css`. The latter stylesheet loads last and owns the multi-page overrides. The foundation still contains unused first-draft selectors; those are not current component specifications. Frontmatter values are descriptive extractions, not a claim that all literal CSS has been converted to variables.

**Verification:** 37 logic, synthetic motion-observer, and server-rendered component tests pass; the production build passes; all 48 served JavaScript modules load after tests. Motion tests verify one-time entrances, focus cancellation, cleanup and missing-API fallbacks with synthetic APIs, not a rendered browser. Prior route/asset HTTP checks and Base/Lasna read-only RPC checks succeeded; those RPC snapshots were not repeated for this visual revision. A permitted Chromium check reproduced system reduced motion disabling all effects, then verified explicit opt-in, advancing silk/liquid animation clocks and transforms, Home entrance triggers, Pause/Resume, route persistence, and off-screen pausing. Home had no horizontal overflow at 390px. A final 1440×1000 screenshot checked the closing text above its liquid accents, compact navbar, and footer toggle (`C:\Users\user\AppData\Local\Temp\opencode\retive-motion-enabled.png`). After Heika requested motion without the enabling step, a follow-up browser check verified fresh Home/Dashboard loads moving automatically while system reduced motion remained true: silk and liquid transforms advanced at the new 10s/8s durations, the health number stayed untransformed, and Pause/Resume worked. The screenshot predates this increased amplitude. These are targeted motion checks, not a full responsive, contrast, screen-reader, or real wallet-extension audit. `frontend/README.md` records the remaining manual checks and known bundle warnings.

This document and `.impeccable/design.json` were finalized after code and verification, as requested. The document check confirmed valid YAML, the eight canonical sections, 24 colors matched to CSS, six resolved sidecar component references, and three valid official SVG assets. No `PRODUCT.md` research baseline is claimed. Glassmorphism is approved for the selected link in the full navbar and the shared compact navbar surface after scrolling. Other glass surfaces remain unapproved.

## Colors

The portable tokens above own the reusable values. Preserve the warm/cool hierarchy already in the product: cool slate text on near-black navy, pale blue support text on silk, electric blue actions, and localized mint/amber feedback.

- `canvas` is the page; `header` subtly separates navigation.
- `panel`, `listener`, and the wallet dropdown are opaque supporting surfaces. The wallet trigger uses the primary-blue fill; the wallet picker remains opaque navy.
- `text` carries normal UI foregrounds; `text-strong` is reserved for emphasis and primary buttons. Docs uses the lighter `reading-text` at comfortable reading sizes; Home prose uses `home-body`.
- `nav-selected` is a faint active-route fill, while `mode-selected` distinguishes the pressed Demo/Live segment.
- `healthy-*` describes a position condition. Mint must not imply successful delivery or a verified active subscription.
- `warning-*` marks risky positions, depleted funding, and failed wallet actions through words as well as color.
- `focus` is the existing 2px keyboard outline with a 5px offset.
- `hairline` divides most quiet surfaces. The silk card uses lighter blue-tinted separators over its background.

The silk gradient remains `linear-gradient(125deg, #081632 3%, #103378 49%, #12346f 72%, #081730 100%)`, with SVG folds and moving orbs. Heika's corrected icon scope keeps Base and Reactive in their original logo colors. Only Ethereum uses `.brand-ethereum { filter: brightness(0) invert(1) }`, alongside white functional SVG icons. Source SVGs and proportions stay unchanged; Retive and wallet-provider artwork also retain their original colors.

**The Centerpiece Rule:** concentrate blue atmosphere in the dashboard position card or the Home illustrative preview. Supporting panels, Docs, and footer do not compete with it.

## Typography

Inter is the sole display/body family, loaded through Google Fonts with system fallbacks. Numeric UI uses inherited tabular numerals. Contract addresses and code use the browser's monospace font; no additional code font is installed.

| Role | Implemented desktop treatment | Responsive treatment |
| --- | --- | --- |
| Dashboard health factor | 92px, weight 550, line-height 1.2 | 72px at ≤760px; 84px once stacked at ≤540px |
| Long health text | 48px for labels such as “No debt” | 36px at ≤760px; 42px at ≤540px |
| Dashboard headline | 32px, weight 450, outside the card | 27px at ≤760px |
| Right-side metrics | 31px, weight 500 | 26px at ≤760px |
| Home headline | Fluid 42–66px, weight 450 | 48px at ≤1100px; 52px at ≤760px; 43px at ≤540px; 39px at ≤360px |
| Home section titles | 35px, weight 450 | 31px at ≤760px |
| Home illustrative number | 86px, weight 500 | 78px at ≤540px |
| Docs page title | 43px, weight 450 | 34px at ≤760px; 30px at ≤540px |
| Docs section title | 29px, weight 450 | 27px at ≤760px |
| Docs prose | 14px, line-height 1.9 | 13px at ≤540px |
| Controls and annotations | Mostly 11–13px | Smallest illustrative annotations remain 9–10px |

Display tracking is bounded at -0.04em in new styles. Headings use text wrapping where implemented; readable prose is separated from dense dashboard labels. Some inherited labels are smaller than the initial brief's 13–14px target and remain visual review points. Do not shrink them further to resolve layout issues.

Live token balances remain bigint until display formatting. Health factors are truncated to two decimals, debt-free positions read “No debt,” and tiny nonzero token amounts use a less-than label rather than being rounded into zero.

## Layout

### Shared shell

The navbar contains Heika's supplied official Retive symbol-and-wordmark lockup, Home/Dashboard/Docs route links, the Demo/Live segmented selector, and the preserved wallet pill. On the Demo dashboard, Simulate price drop / Reset demo sits in the account card, and only in the state that action belongs to. Selecting a mode from another route opens Dashboard.

The header occupies a sticky shell at `top: 0`, with z-index 15. At the page top it has an opaque navy background, an 84px desktop height and 17px/32px padding. The shell retains its height during compaction (126px at ≤960px; 114px at ≤540px), so the document does not reflow. Page links are restored to 12px (11px at ≤760px) and centered in a balanced `minmax(0, 1fr) auto minmax(0, 1fr)` grid. Brand is left; Demo/Live and wallet are right. The Menu disclosure is removed: at the top of the page, neither links nor mode controls are hidden by viewport breakpoints. At ≤960 CSS pixels, brand/actions occupy the first row and centered links the second. Browser zoom and OS scaling change CSS viewport width independently of a display's 1920×1200 hardware resolution. The Base Sepolia/Testnet badge has moved out of the navbar into the footer, inside a 1px outlined rectangle with 12px corners. The footer contains the full official Retive logo at 128px, route links, network wordmarks, and one concise testnet/unaudited notice. Repeated Home/Dashboard testnet announcements are removed; functional Demo labels and Live errors remain.

Past 64 CSS pixels of vertical scroll, the same header becomes a centered `min(360px, 100% - 24px)` by 60px rectangle at `top: 12px`, with 18px corners. It shows only the three page links and a 44px wallet-icon button. Retive and Demo/Live are hidden until the page returns to ≤64px; focus on those controls moves to the active page link before hiding. Wallet state and the anchored dropdown are preserved. The unused shell area passes pointer events through to the page.

### Dashboard · `/dashboard`

- Maximum border-box width 1064px, normally including 32px side padding.
- “A position with peace of mind.” is the page headline outside the hero card. The dashboard has no eyebrow and no narrative paragraph under that headline.
- Reading order is Account, Policy, Reserve, Status. The position card comes first. Policy and Reserve share one row on wide screens, Policy on the left. They stack below 860px. Status stays full width.
- Demo and the Live test-market source label the card `Test market · ETH / rUSD`, with one line under it: “A deterministic market so the protection loop can be demonstrated on demand.” Outstanding debt is on the account card. The card’s one action is Simulate price drop, Simulating…, or Reset demo, and only for the state that action belongs to.
- Live has a second source, default Aave, chosen with `Test market | Aave`. Aave reads the Base Sepolia V3 Pool and shows collateral USD, debt USD, liquidation threshold, and health factor. Zero debt renders “No debt” and is not protectable. Aave shows no Retive reserve and no arming control.
- The top-right status uses a solid rounded rectangle, not a faint outline: `#153d36` fill / `#dcfff1` text, or `#503818` / `#ffdfa3` for risk, with 10px corners, 9px/12px padding, and no border. The Home illustration's badge is unchanged.
- Main card grid is `1.25fr 1fr`, with 50px gap and `12px 40px 42px` padding: health factor and scale on the left; collateral above outstanding debt on the right.
- Right-side metrics use a vertical divider and a horizontal rule between them, not nested cards.
- Policy keeps Off, Auto repay, and Auto top-up visible, with the trigger, per-action amount, and recovery target underneath. The selector is disabled while the demo is running and until reset. Live test-market policy is read-only. Each block has one status line.
- Status follows the reserve in a separate quiet bordered panel: one demo outcome line, or an explicit live delivery / indexing line. The page keeps 36px below that panel, before the footer. The test market is not presented as a lending product.
- Live notices handle network, loading, error, and empty-position states above the card. The disconnected connection banner is removed; connection remains available from the blue navbar wallet button, with unavailable values and inline configuration guidance retained. Readable snapshots include block number, fetch time, and refresh.

### Home · `/`

Maximum border-box width 1240px. The introduction pairs large left-aligned copy with a single silk-blue illustrative position on the right, in a `1.08fr 1fr` grid. The illustration is explicitly not live data. The network rail leads into a two-column mechanism section with numbered steps, a reserve explanation divided by a rule, and a centered demo invitation. Both two-column sections stay in ordinary flow. The left introduction scrolls with the page, and the reserve paragraphs keep a 16px gap. No stock/generated imagery or decorative card grid is used.

### Docs · `/docs`

Maximum border-box width 1180px. A page heading leads into a 205px sticky anchor sidebar and flexible reading column, with a 65px gap. The article is capped at 760px. Seven anchored sections cover the overview, loop, health factor, reserves, modes, deployment, and limitations. Tables can scroll horizontally; long addresses wrap. The sidebar's sticky top is 110px (150px at ≤960px); document scroll padding is 104px (156px at ≤960px) and section scroll margin is 12px to keep anchors below the one- or two-row navbar. The old detailed How it works modal no longer exists.

### Responsive rules

- At ≤1280px, navbar gaps tighten. Network identification now lives in the footer at every width.
- At ≤1100px, Home spacing and Docs sidebar width compact; full-navbar links and mode controls stay visible at the page top.
- At ≤960px, the full navbar uses two rows with brand/actions above centered page links. The scrolled compact navbar stays one row at every width. There is no Menu disclosure.
- At ≤760px, Home sections and Docs become single-column; the Docs sidebar becomes an in-flow anchor list. The inherited dashboard stats become two columns and the demo timeline becomes vertical. The health/metric card remains two columns until 540px.
- At ≤760px, page-link text returns to its original 11px size. The heading action can wrap below the title, left-aligned.
- At ≤540px, the header uses a 100px full Retive logo and a 44px icon-only wallet button with its accessible text retained. Minimum header height is 68px. The health card stacks the score above the two metrics. The footer stacks and its network row wraps.
- At ≤360px, inherited compact content rules remain; no extra navbar rows are introduced.
- Body minimum width is now 320px, overriding the earlier 360px floor. This is an implemented rule, not a claim that 320px rendering has been visually checked.

Legacy 1450px, 1050px, and 480px rules still affect foundation spacing and controls; route-specific rules load after them. Exact extended breakpoints are recorded in the sidecar.

## Elevation & Depth

The original dashboard silk material is preserved: two blurred decorative orbs, SVG folds, and a dark vignette. Home reuses that material in an illustrative preview, not as a full-page animated background. Supporting surfaces are opaque navy with fine borders and little or no shadow.

Each `Silk` instance uses React-generated unique SVG definition IDs. Tests verify multiple instances cannot accidentally share gradient/filter definitions.

### Implemented motion

- Silk orb drift: 6-second alternating directional legs; a full round trip lasts 12 seconds. Existing SVG folds form two independently transformed layers: front 10 seconds, back 12 seconds, rotating/drifting/scaling in opposing directions. Transform ranges are increased (up to 70–75px travel and 18° rotation between extremes), with negative delays to begin mid-cycle. A 12% overscan accommodates the larger motion. The artwork, gradient, filters, and vignette are retained; numbers and labels never loop or rotate.
- Home entrance sequence: native Web Animations API, 520ms, 14px upward travel, `cubic-bezier(.2,.7,.2,1)`. Hero copy uses 70ms stagger, preview 140ms delay, mechanism steps 80ms stagger, reserve columns one shared entrance. No dependency or WebGL renderer is added.
- Closing invitation: two irregular gradient-blue shapes float behind the headline, within a centered 780px-max by 260px masked area. Opacity stays at .52/.42; 8/10-second transform-only loops with 100–105px travel between extremes and negative start offsets. Text remains white and above the decorative layer; gradients and edge masks do not animate.
- Dashboard entrances: 320ms, 10px, with 0/70/140ms safety/monitor/activity delay where those elements exist at route or mode entry. Asynchronously mounted Live content stays static. Existing nodes are remembered, so polling, changing values, and Demo phase updates cannot replay entrances. Revisiting the route can reveal new nodes again.
- One-time entrances are progressively enhanced: no hidden initial CSS. Unsupported observers/animation APIs leave content visible. Keyboard focus cancels a running entrance and prevents pending animation on its containing target.
- The old Demo listener pulse is no longer rendered. Live delivery-unverified status has no active pulse.
- Health marker: 650ms transition, clamped to the visual scale's bounds.
- Demo recovery: one 1.3-second emerald-blue flash, not a perpetual success animation.
- While Demo status is processing, a 14px loading circle sits beside the status line. Pause and reduced motion leave the circle still. Processing text accompanies the visual cue.
- A polite inline outcome alert follows completed or skipped Demo runs and clears on reset. No loading or completion signals are borrowed for Live.
- Motion control: a quiet footer Pause/Resume visual motion button persists across routes until reload. It cancels native entrances, prevents new entrances, freezes the ambient layers, and disables added hover lifts. It does not stop Demo progression, Live reads, or the existing navbar/dropdown and processing feedback.
- Motion default: at Heika's request to remove the limit and show motion without a footer action, `DEFAULT_MOTION` is now `on`. Fresh loads automatically set `html[data-motion-override="true"]`, including when the browser requests reduced motion. The footer offers Pause/Resume; a pause persists across routes but reload restores motion-on. CSS and native animations use the same effective setting. The optional system-preference branch remains in the helper, not as the current default. Demo state progression still runs.
- Ambient visibility: each silk/liquid surface has its own IntersectionObserver; loops pause off-screen and when the document is hidden. Missing observer or preference APIs leave static artwork. No render loop, animated filter, or continuous layout measurement is used.
- Navbar compaction/restoration: 260ms ease for width, height, top offset, background, corner radius, and shadow. No text scaling. The passive scroll listener updates only on threshold crossings; reduced motion disables transitions.
- Button feedback stays local to Home and Dashboard: enabled primary actions lift 2px, text-link arrows move 3px over 180ms, with equivalent focus feedback. Hover translation is restricted to fine pointers and disabled for reduced/paused motion. Docs reading content and footer remain still.

Shadows and timing values are recorded in `.impeccable/design.json`.

### Glassmorphism status

Heika approved glassmorphism on the selected page-navigation link in the full navbar and on the shared compact navbar when scrolled. It uses a `#ffffff14` translucent fill, `#ffffff35` border, 12px backdrop blur with 140% saturation, and a faint inset top highlight. Unsupported blur and reduced-transparency preferences fall back to opaque `#1c2638`. The active fill persists on hover. The compact navbar uses `#0c1729bf`, an 18px backdrop blur at 140% saturation, and a `#ffffff2b` outline. Unsupported blur or reduced transparency uses opaque `#101c30`. In compact mode there are no nested glass pills: active navigation uses an underline and the wallet icon retains its opaque primary-blue background. The full navbar, wallet picker, safety panel, and primary action remain opaque. The wallet dropdown remains opaque with no backdrop or screen takeover.

The earlier proposed lower metric pane is superseded by the approved two-column layout. If Heika later approves an experiment, test a single dark translucent backing behind the right-side metric stack. Do not add nested glass cards, reduce numeric contrast, or make the primary action transparent. A starting test could use 72–84% navy opacity with a static 10–14px backdrop blur, subject to an opaque fallback, reduced-transparency support, contrast measurements across the animation, and mobile performance review. These are proposals, not tokens or current component variants.

**The Legibility Rule:** preserve readable metrics and opaque primary actions before pursuing material effects.

## Shapes

Controls remain pill-shaped, using the existing 99px/999px CSS values. The dashboard hero uses 24px corners (21px in inherited mobile rules), the Home preview 25px, the safety panel 19px, live notices 16px, and the wallet dropdown 20px. Small badges use 4px corners; Docs callouts use only right-side 10px corners and a blue left edge.

Functional icons are flat-white 1.5px-stroke SVGs with rounded caps and joins. `svg[stroke="currentColor"] { stroke: #fff }` makes glyphs white without changing status text, badge fills, or the SVG silk gradients. Only Ethereum uses the white image filter; Base, Reactive, Retive, and wallet-provider logos keep their original colors. The initial interface-icon checks passed across Home, Dashboard, and Docs. After the scope correction, browser checks confirmed all Home Base/Reactive instances are unfiltered and Ethereum alone retains the white filter; the production build passes. Retive's earlier custom inline SVG and typed wordmark have been replaced by Heika's supplied official artwork. The original is preserved in `frontend/assets/retive-original.png`; no new symbol or replacement lettering is drawn.

- `retive-full.png` is an 827×292 transparent crop of the original symbol plus white lettering. Navbar display width is 128px (100px at ≤540px) with automatic height and unchanged aspect ratio. Do not append the previous extra period.
- `retive-mark.png` is a 325×325 symbol-only crop without lettering. The favicon is a 48×48 PNG derived from this symbol. The footer now uses the full symbol-and-wordmark asset at 128px instead.
- Only the near-uniform navy background is keyed out. The original blue artwork and white lettering retain their source pixels. `scripts/prepare-logo.py` reproduces the crops using Pillow; frontend builds do not require Python.
- The two cropped files were inspected for intact edges, proportions, and absence of lettering in the symbol crop. All three served PNGs return HTTP 200. These asset checks do not replace browser-layout verification.

Network branding uses official local SVGs from `frontend/public/brands/`:

- Reactive is a full gradient/white wordmark. Preserve its proportions; never squeeze it into a square icon slot.
- Base is the official current blue rounded-square path, not a circular glyph placeholder.
- Ethereum is the official purple diamond asset, not the old text diamond.

`public/brands/README.md` records source URLs and handling. Repeated decorative logos use empty alt text; stand-alone identity marks have accessible names. Network branding does not imply partnership or endorsement.

## Components

### Navigation and mode controls

React Router links expose active-page semantics. Demo/Live uses two buttons with `aria-pressed` in a labeled group. Switching modes resets the local demo; navigating between routes preserves it. The simulation action lives outside the hero and is disabled during a run. Auto-repay switching is only editable before a demo begins.

### Wallet pill and anchored dropdown

The trigger retains its border and pill appearance, with primary blue `#3874f5`, white text, and `#4c84ff` hover as requested by Heika. Small-screen and scrolled 44px wallet icons retain the same blue fill and accessible label. The dropdown enters over 160ms with a 4px downward settle and opacity from 0.6 to 1; reduced motion disables this entrance. The non-modal `role="dialog"` dropdown sits 16px below the trigger, right-aligned, with width `min(360px, 100vw - 32px)` and a viewport-bounded scrolling height. It discovers installed injected/EIP-6963 wallets, gives no-wallet/pending/error states, and exposes account/network details and disconnect. Wallet logos come directly from connector `icon` metadata; missing/broken artwork uses a generic icon. Escape, outside pointer/focus dismissal, and focus return on explicit close or completed connection/disconnect are implemented without a focus trap. No signatures, transactions, or WalletConnect QR pairing are added.

### Position presentation

The same visual card serves Demo and Live, but data paths are separate. Demo uses local float fixtures and explicit scripted labels. Live uses wallet-address-keyed on-chain queries and bigint formatting. The scale labels now run from At risk 1.00 to Healthier 2.00; they do not claim “Protected” at 1.30. The scale is illustrative, not a forecast or guarantee.

Live has explicit disconnected, wrong-network, loading, error, empty-position, debt-free, and risky-position states. A failed refresh hides previous values. Missing live latency always remains an em dash with an explanation, never the demo's 2,800 ms figure.

### Protection and activity

Demo offers mutually exclusive Auto repay (Reduce debt · uses rUSD) and Auto top-up (Add collateral · uses ETH). A separate labeled automatic-protection switch affects Demo spending only. Your safety net shows the selected reserve beside Deposit funds, which opens a native dialog using simulated wallet funds, with validation and an explicit no-transaction result. Funding does not immediately add collateral or repay. V2 Demo starts at 1.60, triggers at or below 1.30, and visibly progresses through capped callbacks toward 2.00. The default ETH reserve exhausts at 1.95; show that shortfall rather than claiming recovery. Display the target separately from the trigger, keep debt unchanged for top-up, and allow reset after exhaustion. Live configuration stays read-only with Deposit funds disabled and explained; it defaults to the verified isolated V2 deployment. V1 remains an explicit historical configuration, not the default.

Callback reserve, threshold, and per-action repayment are attributed only to the callback's configured `protectedUser`. Unrelated wallets see an explicit uncovered state, not another user's balance. Empty reserves and unreadable callback configuration have their own explanations. A funded callback never becomes an “active guard” claim.

The demo timeline retains detection/evaluation/repayment states, including skipped repayment with unchanged debt/reserve. The “Two networks…” subtitle is removed. Active logos expose `aria-busy`, processing labels take priority over completed timings, and a persistent polite result notice states the simulated outcome. Live activity is explicitly not indexed yet and provides explorer/Docs links instead of invented transactions.

### Documentation and notices

Docs owns the full mechanism explanation. Quiet callouts identify important limitations; contract links include chain names and complete addresses. The deployment milestone presents five verified V2 addresses and all nine historical TopUp recovery receipts, distinguishing this one successful run from current wallet status and from separate V1 repayment proof. V2 Repay is not live-proven. The 3.8-second observation belongs only in the historical explanation, never the current-position latency metric. Point-in-time successful reads are not treated as receipt proof.

### Accessibility and verification boundaries

A skip link, main landmarks, route titles, route-change focus handling, non-modal wallet dropdown and always-visible responsive navigation, visible keyboard outlines, textual status, polite status regions, table captions/headers, address wrapping, and reduced-motion rules are present. Render tests verify markup and several states, not focus restoration, screen-reader operation, visual contrast, touch ergonomics, wallet prompts, or layout at any viewport. Those require manual review.

**The Truthful State Rule:** wallet connection, a readable position, or a funded reserve is not proof of active or successful protection.

## Do's and Don'ts

### Do

- Preserve the approved blue silk material and wallet-button appearance.
- Keep the page headline outside the health card, with score left and supporting metrics stacked right on desktop.
- Keep the simulation action on the account card and simulated/live data paths separate; Demo/Live stays in the full navbar and is intentionally hidden in the compact scrolled state. Live’s Test market / Aave control stays inside the Live dashboard.
- Use official local assets with source provenance and unchanged proportions.
- Keep Home expressive, Dashboard precise, and Docs readable.
- Update the design reference after implementation and verification.

### Don't

- Never present simulated balances, activity, or timing as live data.
- Do not attribute the single-user callback reserve to an unrelated wallet.
- Do not describe contract reads as proof of end-to-end protection.
- Do not spread gradients, backdrop blur, or glow across supporting panels.
- Do not describe proposed glass variants or unused legacy CSS as implemented design.
- Do not claim visual, accessibility, responsive, or real-wallet verification from a passing build or SSR test.
