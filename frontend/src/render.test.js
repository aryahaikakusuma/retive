import test, { after } from "node:test";
import assert from "node:assert/strict";
import React from "react";
import { renderToStaticMarkup } from "react-dom/server";
import { MemoryRouter } from "react-router-dom";
import { WagmiProvider, createConfig, http } from "wagmi";
import { QueryClient, QueryClientProvider } from "@tanstack/react-query";
import { createServer } from "vite";
import { initialState, demoReducer } from "./demo.js";
import { walletConfig } from "./wallet.js";
import { AAVE_POOL, BASE_CHAIN_ID, aaveQueryKey, liveQueryKey, protectionQueryKey, V1_DEPLOYMENT, V2_DEPLOYMENT } from "./live.js";
import { maxUint256, parseEther } from "viem";

// Render actual JSX with Vite, without a browser, wallet, RPC request, or added test framework.
const server = await createServer({
  // Never invalidate a running dev server's optimized dependencies.
  cacheDir: "node_modules/.vite-tests",
  server: { middlewareMode: true, hmr: false },
  optimizeDeps: { noDiscovery: true, include: [] },
  appType: "custom",
});
after(() => server.close());
const { Home, Docs, NotFound } = await server.ssrLoadModule("/src/Pages.jsx");
const { default: Dashboard } = await server.ssrLoadModule("/src/Dashboard.jsx");
const { Silk, Logo, Footer, WalletLogo } = await server.ssrLoadModule("/src/ui.jsx");
const { App, WalletDropdown, isNavbarCompact } = await server.ssrLoadModule("/src/main.jsx");
const render = (element) =>
  renderToStaticMarkup(React.createElement(MemoryRouter, null, element));

test("Home renders dashboard and Docs links and official local brand assets", () => {
  const html = render(React.createElement(Home, { startDemo() {} }));
  assert.match(html, /Markets move/);
  assert.match(html, /href="\/dashboard"/);
  assert.match(html, /href="\/docs"/);
  for (const brand of ["reactive", "base", "ethereum"])
    assert.ok(html.includes(`/brands/${brand}.svg`));
  assert.match(html, /Illustrative position/);
  assert.doesNotMatch(html, /home-sticky-intro/);
});
test("Home motion is decorative and initially visible without animation setup", () => {
  const html = render(React.createElement(Home, { startDemo() {} }));
  assert.equal((html.match(/class="liquid-shape /g) ?? []).length, 2);
  assert.match(html, /closing-liquid ambient-motion" aria-hidden="true" data-moving="false"/);
  assert.match(html, /silk ambient-motion" aria-hidden="true" data-moving="false"/);
  assert.match(html, /silk-flow-front/);
  assert.match(html, /silk-flow-back/);
  assert.match(html, /data-reveal=""/);
  assert.doesNotMatch(html, /opacity:\s*0|visibility:\s*hidden|hidden=""/);
  const docs = render(React.createElement(Docs));
  assert.doesNotMatch(docs, /data-reveal|liquid-shape/);
});

test("shared footer exposes a motion pause control without touching Demo controls", () => {
  const html = renderWalletUI(React.createElement(App));
  assert.match(html, /data-motion-stopped="true"/);
  assert.match(html, /class="motion-control" type="button" aria-pressed="false"/);
  assert.match(html, /Pause visual motion/);
  assert.match(html, /aria-label="Dashboard mode"/);
});

test("Docs contains every in-page anchor, deployed addresses, and limitations", () => {
  const html = render(React.createElement(Docs));
  for (const id of [
    "overview",
    "reactive-loop",
    "health-factor",
    "reserves",
    "demo-live",
    "deployment",
    "limitations",
  ]) {
    assert.ok(html.includes(`href="#${id}"`));
    assert.ok(html.includes(`id="${id}"`));
  }
  assert.match(html, /V2 top-up recovery, verified on-chain/);
  for (const address of Object.values(V2_DEPLOYMENT.addresses)) assert.ok(html.includes(address));
  assert.equal((html.match(/\/tx\/0x/g) ?? []).length, 9);
  assert.match(html, /historical results/);
  assert.match(html, /V2 Repay has not been live-proven/);
  assert.doesNotMatch(html, /not deployed|needs deployment|same address on/);
});
test("Demo renders the external heading before the two-column card", () => {
  const html = render(
    React.createElement(Dashboard, {
      mode: "demo",
      state: initialState,
      dispatch() {},
    }),
  );
  assert.ok(
    html.indexOf("A position with peace of mind.") <
      html.indexOf("hero-card position-card"),
  );
  assert.ok(html.indexOf("hero-card position-card") < html.indexOf('id="protection-title"'));
  assert.ok(html.indexOf('id="protection-title"') < html.indexOf('id="reserve-title"'));
  assert.ok(html.indexOf('id="reserve-title"') < html.indexOf('id="activity-title"'));
  assert.doesNotMatch(html, /Two networks|Testnet only|listener-strip|simulated active|simulated paused|Your safety net/);
  assert.match(html, /Test market · ETH \/ rUSD/);
  assert.match(html, /A deterministic market so the protection loop can be demonstrated on demand\./);
  assert.match(html, /Outstanding debt/);
  assert.match(html, /position-columns/);
  assert.match(html, /1\.60/);
  assert.match(html, /class="subtle-badge">Demo<\/span>/);
  const account = html.slice(html.indexOf("hero-card position-card"), html.indexOf('id="protection-title"'));
  assert.match(account, /class="primary-button account-simulate"/);
  assert.match(account, /Simulate price drop/);
  assert.doesNotMatch(html.slice(0, html.indexOf("hero-card")), /Simulate price drop/);
});
test("account simulation action disables during a run and becomes reset after completion", () => {
  let state = demoReducer(initialState, { type: "start" });
  const output = () => render(React.createElement(Dashboard, { mode: "demo", state, dispatch() {} }));
  assert.match(output(), /class="primary-button account-simulate" disabled=""/);
  assert.match(output(), /Simulating…/);
  assert.match(output(), /Trigger at or below/);
  assert.match(output(), /0\.25[\s\S]*rUSD/);
  assert.match(output(), /1\.30[\s\S]*HF/);
  assert.equal((output().match(/policy-select" role="group"[\s\S]*?<\/div>/)[0].match(/disabled=""/g) ?? []).length, 3);
  for (let i = 0; i < 4; i++) state = demoReducer(state, { type: "advance" });
  assert.match(output(), /Reset demo/);
  assert.match(output(), /Trigger at or below/);
  assert.doesNotMatch(output(), /class="primary-button account-simulate" disabled/);
  assert.equal((output().match(/policy-select" role="group"[\s\S]*?<\/div>/)[0].match(/disabled=""/g) ?? []).length, 3);
});
test("unarmed demo offers only the policy selector", () => {
  const state = demoReducer(initialState, { type: "toggle" });
  const html = render(React.createElement(Dashboard, { mode: "demo", state, dispatch() {} }));
  assert.match(html, /aria-pressed="true">Off</);
  assert.doesNotMatch(html, /Simulate price drop|Deposit funds/);
  assert.match(html, /Auto repay/);
  assert.match(html, /Auto top-up/);
});

test("disabled demo acknowledges callbacks but never claims assets were spent", () => {
  let state = demoReducer(initialState, { type: "toggle" });
  for (const type of ["start", "advance", "advance", "advance"])
    state = demoReducer(state, { type });
  const html = render(
    React.createElement(Dashboard, { mode: "demo", state, dispatch() {} }),
  );
  assert.match(html, /Protection skipped/);
  assert.match(html, /callback fees may still apply/);
  assert.match(html, /1\.30/);
});
test("disconnected Live omits the duplicate wallet banner and never renders demo balances or events", () => {
  const client = new QueryClient({
    defaultOptions: { queries: { retry: false } },
  });
  const html = render(
    React.createElement(
      WagmiProvider,
      { config: walletConfig, reconnectOnMount: false },
      React.createElement(
        QueryClientProvider,
        { client },
        React.createElement(Dashboard, {
          mode: "live",
          state: initialState,
        }),
      ),
    ),
  );
  assert.doesNotMatch(html, /Connect your wallet|Connect wallet|class="live-notice"/);
  assert.match(html, /aria-label="Live source"/);
  assert.match(html, /aria-pressed="true">Aave</);
  assert.match(html, /Aave V3 · Base Sepolia/);
  assert.match(html, /0x8bAB6d1b75f19e9eD9fCe8b9BD338844fF79aE27/);
  assert.match(html, /Retive does not protect this market/);
  assert.match(html, /Live · no data/);
  assert.match(html, /Connect on Base Sepolia to read this Aave position/);
  assert.match(html, /No Retive reserve for this market/);
  assert.doesNotMatch(html, /0\.001|2,800|1\.60|Simulate price drop|Deposit funds|Auto repay|historical V2|Scripted demo/);
  client.clear();
});
function renderLiveSnapshot({
  address,
  protectedUser = address,
  chainId = BASE_CHAIN_ID,
  debt = parseEther("1"),
  collateral = parseEther("0.002"),
  reserve = parseEther("0.4321"),
  deployment = V1_DEPLOYMENT,
  action = 1,
  collateralReserveBalance = parseEther("0.0005"),
  configurationUnavailable = false,
}) {
  // Disable persistence only in this fixture: hydration otherwise clears the
  // synthetic connection when reconnectOnMount is false.
  const config = createConfig({
    chains: walletConfig.chains,
    storage: null,
    connectors: [],
    transports: Object.fromEntries(
      walletConfig.chains.map((chain) => [chain.id, http()]),
    ),
  });
  const client = new QueryClient({
    defaultOptions: { queries: { retry: false } },
  });
  config.setState({
    ...config.state,
    chainId,
    status: "connected",
    current: "test",
    connections: new Map([
      [
        "test",
        {
          accounts: [address],
          chainId,
          connector: {
            uid: "test",
            id: "test",
            name: "Test wallet",
            type: "mock",
          },
        },
      ],
    ]),
  });
  client.setQueryData(liveQueryKey(address, deployment), {
    collateral,
    debt,
    health: parseEther("1.44"),
    price: parseEther("2000"),
    blockNumber: 123n,
  });
  if (!configurationUnavailable) client.setQueryData(protectionQueryKey(deployment), {
    protectedUser,
    reserve,
    threshold: parseEther("1.3"),
    repayAmount: parseEther("0.25"),
    version: deployment.version,
    action,
    topUpAmount: parseEther("0.00025"),
    collateralReserveBalance,
    callbackGasBalance: parseEther("0.00123"),
    targetHealth: deployment.version === 2 ? parseEther("2") : undefined,
    recoveryActive: deployment.version === 2 ? true : undefined,
  });
  try {
    return render(
      React.createElement(
        WagmiProvider,
        { config, reconnectOnMount: false },
        React.createElement(
          QueryClientProvider,
          { client },
          React.createElement(Dashboard, {
            mode: "live",
            state: initialState,
            deployment,
            source: "market",
          }),
        ),
      ),
    );
  } finally {
    client.clear();
  }
}
const testAddress = "0x0000000000000000000000000000000000000001";
function renderAave(account) {
  const config = createConfig({
    chains: walletConfig.chains,
    storage: null,
    connectors: [],
    transports: Object.fromEntries(walletConfig.chains.map((chain) => [chain.id, http()])),
  });
  const client = new QueryClient({ defaultOptions: { queries: { retry: false } } });
  config.setState({
    ...config.state,
    chainId: BASE_CHAIN_ID,
    status: "connected",
    current: "test",
    connections: new Map([["test", {
      accounts: [testAddress],
      chainId: BASE_CHAIN_ID,
      connector: { uid: "test", id: "test", name: "Test wallet", type: "mock" },
    }]]),
  });
  if (account) client.setQueryData(aaveQueryKey(testAddress), account);
  try {
    return render(React.createElement(WagmiProvider, { config, reconnectOnMount: false },
      React.createElement(QueryClientProvider, { client },
        React.createElement(Dashboard, { mode: "live", state: initialState }))));
  } finally { client.clear(); }
}
test("Aave live renders account fields and refuses to protect a debt-free position", () => {
  const open = renderAave({
    totalCollateralBase: 150000000000n,
    totalDebtBase: 100000000000n,
    currentLiquidationThreshold: 8250n,
    healthFactor: parseEther("1.44"),
    blockNumber: 99n,
  });
  assert.match(open, /1500/);
  assert.match(open, /1000/);
  assert.match(open, /82\.5%/);
  assert.match(open, /1\.44/);
  assert.match(open, /No Retive policy is attached/);
  assert.match(open, /Protection loop is not connected/);
  assert.doesNotMatch(open, /Deposit funds|Auto repay|Simulate price drop/);
  const free = renderAave({
    totalCollateralBase: 50000000000n,
    totalDebtBase: 0n,
    currentLiquidationThreshold: 8000n,
    healthFactor: maxUint256,
    blockNumber: 100n,
  });
  assert.match(free, /health-number-text">No debt/);
  assert.match(free, /This position cannot be protected/);
  assert.match(renderAave({
    totalCollateralBase: 0n,
    totalDebtBase: 0n,
    currentLiquidationThreshold: 0n,
    healthFactor: maxUint256,
    blockNumber: 101n,
  }), /No Aave position/);
  assert.equal(AAVE_POOL.length, 42);
});
test("connected Live displays only the matching user's callback reserve", () => {
  const own = renderLiveSnapshot({ address: testAddress });
  assert.match(own, /0\.4321/);
  assert.match(own, /1\.44/);
  assert.match(own, /Outstanding debt/);
  assert.ok(own.indexOf("hero-card position-card") < own.indexOf('id="protection-title"'));
  assert.ok(own.indexOf('id="protection-title"') < own.indexOf("live-activity"));
  assert.doesNotMatch(own, /loop-result|aria-busy="true"|heading-simulate/);
  assert.match(own, /does not verify subscription health/);
  const other = renderLiveSnapshot({
    address: testAddress,
    protectedUser: "0x0000000000000000000000000000000000000002",
  });
  assert.match(other, /configured for another wallet/);
  assert.doesNotMatch(other, /0\.4321/);
});
test("wrong network hides cached position and reserve from Live markup", () => {
  const html = renderLiveSnapshot({ address: testAddress, chainId: 1 });
  assert.match(html, /Switch to Base Sepolia/);
  assert.doesNotMatch(html, /0\.4321|1\.44/);
});
test("Live empty and debt-free snapshots have explicit states", () => {
  assert.match(
    renderLiveSnapshot({ address: testAddress, debt: 0n, collateral: 0n }),
    /No lending position/,
  );
  assert.match(
    renderLiveSnapshot({ address: testAddress, debt: 0n }),
    /health-number-text">No debt/,
  );
  assert.match(
    renderLiveSnapshot({ address: testAddress, reserve: 0n }),
    /callback reserve is empty/,
  );
});

test("policy selector and reserve expose one control each", () => {
  const html = render(React.createElement(Dashboard, { mode: "demo", state: initialState, dispatch() {} }));
  const panel = html.slice(html.indexOf('id="protection-title"'), html.indexOf('id="activity-title"'));
  assert.match(panel, /Deposit funds/);
  assert.match(panel, /aria-haspopup="dialog"/);
  assert.match(panel, /Reduce debt · uses rUSD/);
  assert.match(panel, /Auto repay/);
  assert.match(panel, /Auto top-up/);
  assert.doesNotMatch(panel, /Enable automatic protection|Add collateral · uses ETH/);
  assert.match(panel, /<dialog[^>]*aria-labelledby=/);
  assert.match(panel, /Amount \(rUSD\)/);
  assert.match(panel, /Simulated funds only/);
  assert.match(panel, /Add demo funds/);
});

test("funded top-up preview reports three callbacks to target and unchanged debt", () => {
  let state = demoReducer(initialState, { type: "select", strategy: "topUp" });
  state = demoReducer(state, { type: "deposit", amount: "0.0001" });
  for (const type of ["start", "advance", "advance", "advance", "advance", "advance"]) state = demoReducer(state, { type });
  const html = render(React.createElement(Dashboard, { mode: "demo", state, dispatch() {} }));
  assert.match(html, /0\.001538461538/);
  assert.match(html, /0\.000538461538 ETH added/);
  assert.match(html, /Debt unchanged;.*health factor reached 2\.00 in 3 spending callbacks/);
  assert.match(html, /Amount \(ETH\)/);
  assert.doesNotMatch(html, /0\.25 rUSD repaid/);
  assert.match(html, /class="primary-button" disabled="" aria-haspopup="dialog"/);
});

test("exhausted top-up preview shows a shortfall, resets, and never claims target reached", () => {
  let state = demoReducer(initialState, { type: "select", strategy: "topUp" });
  for (const type of ["start", "advance", "advance", "advance", "advance"]) state = demoReducer(state, { type });
  const html = render(React.createElement(Dashboard, { mode: "demo", state, dispatch() {} }));
  assert.match(html, /Reserve exhausted at 1\.95; target 2\.00 not reached/);
  assert.match(html, /Reset demo/);
  assert.doesNotMatch(html, /Demo complete|aria-busy="true"/);
});

const v2Fixture = { version: 2, addresses: { ...V1_DEPLOYMENT.addresses,
  lending: "0x0000000000000000000000000000000000000008",
  callback: "0x0000000000000000000000000000000000000009" } };
test("V2 Live shows selected action and distinguishes collateral reserve from gas", () => {
  const html = renderLiveSnapshot({ address: testAddress, deployment: v2Fixture, action: 2 });
  assert.match(html, /Auto top-up/);
  assert.match(html, /ETH protection reserve/);
  assert.match(html, /0\.0005/);
  assert.match(html, /0\.00123/);
  assert.match(html, /Callback gas · separate/);
  assert.match(html, /Recovery target: 2 HF · Cycle state: active/);
  assert.match(html, /Deposits are unavailable in read-only Live/);
  assert.match(html, /class="primary-button" disabled="" aria-describedby="live-deposit-note"/);
  assert.doesNotMatch(html, /<dialog|Add demo funds/);
});
test("V2 Off, empty ETH and unrelated wallet never imply available top-up", () => {
  assert.match(renderLiveSnapshot({ address: testAddress, deployment: v2Fixture, action: 0 }), /Protection spending is off on-chain/);
  assert.match(renderLiveSnapshot({ address: testAddress, deployment: v2Fixture, action: 2, collateralReserveBalance: 0n }), /ETH protection reserve is empty/);
  const other = renderLiveSnapshot({ address: testAddress, protectedUser: "0x0000000000000000000000000000000000000002", deployment: v2Fixture, action: 2 });
  assert.doesNotMatch(other, /0\.0005|0\.4321|0\.00123/);
  assert.match(renderLiveSnapshot({ address: testAddress, configurationUnavailable: true }), /Protection threshold unknown/);
});

test("Retive branding uses the supplied full lockup and symbol-only variant", () => {
  const full = render(React.createElement(Logo));
  assert.match(full, /src="\/brands\/retive-full\.png"/);
  assert.match(full, /alt="Retive"/);
  assert.doesNotMatch(full, /<svg|wordmark-period/);
  const symbol = render(React.createElement(Logo, { iconOnly: true }));
  assert.match(symbol, /src="\/brands\/retive-mark\.png"/);
  assert.doesNotMatch(symbol, /retive-full/);
  const footer = render(React.createElement(Footer));
  assert.match(footer, /src="\/brands\/retive-full\.png"/);
  assert.doesNotMatch(footer, /retive-mark\.png/);
  assert.match(footer, /class="footer-network-badge"/);
  assert.match(footer, /Base Sepolia/);
  assert.match(footer, /<small>Testnet<\/small>/);
  assert.match(footer, /class="footer-hackathon"/);
  assert.match(footer, /href="https:\/\/dorahacks\.io\/hackathon\/reactive-omni-buildathon"/);
  assert.match(footer, /src="\/brands\/dorahacks\.svg"/);
  assert.match(footer, /alt="DoraHacks"/);
  assert.match(footer, /Reactive Omni Buildathon/);
  assert.match(footer, /target="_blank"/);
  assert.match(footer, /rel="noreferrer"/);
});

test("Demo marks only the active logo busy, then announces the outcome and clears on reset", () => {
  let state = initialState;
  const output = () => render(React.createElement(Dashboard, { mode: "demo", state, dispatch() {} }));
  assert.doesNotMatch(output(), /aria-busy="true"|Demo complete/);
  for (const action of ["start", "advance", "advance"]) {
    state = demoReducer(state, { type: action });
    const html = output();
    assert.equal((html.match(/aria-busy="true"/g) ?? []).length, 1);
    assert.match(html, /class="status-spinner"/);
    assert.doesNotMatch(html, /network-loading-mark|step-network/);
    assert.match(html, /Processing…/);
    assert.doesNotMatch(html, /Demo complete/);
  }
  state = demoReducer(state, { type: "advance" });
  assert.match(output(), /1 spending callbacks · 0.25 rUSD repaid · continuing toward 2.00/);
  assert.match(output(), /aria-busy="true"/);
  state = demoReducer(state, { type: "advance" });
  assert.match(output(), /role="status" aria-live="polite" aria-atomic="true"/);
  assert.match(output(), /Demo complete · 0.35 rUSD repaid/);
  assert.doesNotMatch(output(), /aria-busy="true"|status-spinner/);
  state = demoReducer(state, { type: "reset" });
  assert.doesNotMatch(output(), /Demo complete|Demo skipped/);
  state = demoReducer(state, { type: "toggle" });
  for (const type of ["start", "advance", "advance", "advance"]) state = demoReducer(state, { type });
  assert.match(output(), /Demo skipped/);
  assert.doesNotMatch(output(), /Demo complete|aria-busy="true"/);
});

function renderWalletUI(element) {
  const client = new QueryClient();
  try {
    return render(React.createElement(WagmiProvider, { config: walletConfig, reconnectOnMount: false },
      React.createElement(QueryClientProvider, { client }, element)));
  } finally { client.clear(); }
}

test("navbar keeps full logo and controls at the top while testnet identity lives in the footer", () => {
  const html = renderWalletUI(React.createElement(App));
  assert.match(html, /class="navbar-shell"/);
  assert.doesNotMatch(html, /navbar-shell is-compact/);
  const header = html.match(/<header[\s\S]*?<\/header>/)?.[0];
  assert.ok(header);
  assert.match(header, /retive-full.png/);
  assert.doesNotMatch(header, /network-badge|Base Sepolia|Testnet/);
  const navigation = header.match(/<nav[\s\S]*?<\/nav>/)?.[0];
  assert.ok(navigation);
  assert.equal((navigation.match(/<a /g) ?? []).length, 3);
  assert.match(header, /aria-label="Dashboard mode"/);
  assert.match(header, />Demo<\/button>/);
  assert.match(header, />Live<\/button>/);
  assert.doesNotMatch(header, /navbar-menu|navbar-navigation|navbar-simulate|heading-simulate/);
  assert.match(html, /aria-haspopup="dialog"/);
  assert.doesNotMatch(html, /<dialog|wallet-dropdown-content/);
});

test("navbar compacts past 64px and restores the full header near the top", () => {
  for (const y of [-10, 0, 32, 64]) assert.equal(isNavbarCompact(y), false);
  for (const y of [65, 500, 1200]) assert.equal(isNavbarCompact(y), true);
  assert.deepEqual([0, 65, 200, 64, 0].map(isNavbarCompact), [false, true, true, false, false]);
});

test("wallet picker is a non-modal dropdown with no backdrop", () => {
  const props = { open: true, onClose() {}, anchorRef: { current: null } };
  const html = renderWalletUI(React.createElement(WalletDropdown, props));
  assert.match(html, /id="wallet-dropdown"/);
  assert.match(html, /role="dialog" aria-modal="false"/);
  assert.match(html, /Close wallet dropdown/);
  assert.match(html, /Looking for installed wallets/);
  assert.doesNotMatch(html, /<dialog|Testnets only/);
  assert.equal(renderWalletUI(React.createElement(WalletDropdown, { ...props, open: false })), "");
});

test("wallet branding uses connector-supplied artwork with a generic fallback", () => {
  const html = render(React.createElement(WalletLogo, { connector: { icon: "data:image/svg+xml,wallet-art", name: "Wallet" } }));
  assert.match(html, /src="data:image\/svg\+xml,wallet-art"/);
  assert.match(html, /alt=""/);
  assert.match(render(React.createElement(WalletLogo, { connector: {} })), /wallet-logo-fallback/);
});

test("multiple silk instances have independent SVG definition IDs", () => {
  const html = render(
    React.createElement(
      "div",
      null,
      React.createElement(Silk),
      React.createElement(Silk),
    ),
  );
  const ids = [...html.matchAll(/ id="([^"]+)"/g)].map((match) => match[1]);
  assert.equal(ids.length, 6);
  assert.equal(new Set(ids).size, 6);
});
test("unknown routes have a recovery destination", () => {
  assert.match(render(React.createElement(NotFound)), /Back to Home/);
});
