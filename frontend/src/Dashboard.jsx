import React, { useState } from "react";
import { Link } from "react-router-dom";
import { useConnection, useSwitchChain } from "wagmi";
import { useQuery } from "@tanstack/react-query";
import { Brand, Icon, Silk } from "./ui.jsx";
import { useReveal } from "./motion.jsx";
import { isRunning, positionFor } from "./demo.js";
import {
  AAVE_POOL,
  LIVE_DEPLOYMENT,
  aaveCanProtect,
  aaveHealthText,
  aaveQueryKey,
  protectionQueryKey,
  gasQueryKey,
  BASE_CHAIN_ID,
  formatBaseUsd,
  formatThresholdBps,
  healthText,
  liveGate,
  liveQueryKey,
  protectionFor,
  units,
} from "./live.js";
import { lasnaClient, readAaveAccount, readPosition, readProtection } from "./wallet.js";
import { DemoFunding } from "./ReserveFunding.jsx";

const MARKET_NOTE = "A deterministic market so the protection loop can be demonstrated on demand.";

function demoView(state) {
  if (state.phase === "recovered") return "recovered";
  if (state.phase === "exhausted" || state.phase === "paused") return "stopped";
  if (isRunning(state.phase)) return "triggered";
  if (!state.enabled) return "unarmed";
  return "armed";
}

const viewBadge = {
  unarmed: "Unarmed",
  armed: "Healthy",
  triggered: "Triggered",
  recovered: "Recovered",
  stopped: "Stopped",
};

function PositionCard({
  market,
  marketNote,
  score,
  status,
  risk,
  recovered,
  scale,
  collateral,
  collateralUnit,
  collateralNote,
  debt,
  debtUnit,
  extra,
  action,
}) {
  return (
    <section
      className={`hero-card position-card ${risk ? "hero-risk" : ""} ${recovered ? "hero-recovered" : ""}`}
      aria-label="Account"
      data-reveal="quick"
    >
      <Silk />
      <div className="hero-topline">
        <div className="market-heading">
          <strong>{market}</strong>
          <p>{marketNote}</p>
        </div>
        <span className={`health-badge ${risk ? "health-warning" : ""}`}>
          <Icon name={risk ? "activity" : "info"} size={13} />
          {status}
        </span>
      </div>
      <div className="position-columns">
        <div className="health-center">
          <div className="health-label">
            Health factor{" "}
            <Link to="/docs#health-factor" aria-label="How health factor is calculated">
              <Icon name="info" size={14} />
            </Link>
          </div>
          <div className={`health-number ${Number.isNaN(Number(score)) || score.length > 7 ? "health-number-text" : ""}`}>
            {score}
            {typeof scale === "number" && <span className="health-number-dot" />}
          </div>
          {typeof scale === "number" && (
            <div className="health-scale">
              <div className="scale-track">
                <span
                  className="scale-marker"
                  style={{ left: `${Math.min(100, Math.max(0, ((scale - 0.8) / 1.2) * 100))}%` }}
                />
              </div>
              <div className="scale-labels">
                <span>At risk <span>1.00</span></span>
                <span>Healthier <span>2.00</span></span>
              </div>
            </div>
          )}
          {action}
        </div>
        <div className="position-details">
          <div className="hero-metric">
            <span>Collateral</span>
            <strong>{collateral} <small>{collateralUnit}</small></strong>
            {collateralNote && <p>{collateralNote}</p>}
          </div>
          <div className="hero-metric">
            <span>Outstanding debt</span>
            <strong>{debt} {debtUnit && <small>{debtUnit}</small>}</strong>
          </div>
          {extra}
        </div>
      </div>
    </section>
  );
}

function PolicySelect({ state, dispatch, disabled = false }) {
  const selected = state.enabled ? state.strategy : "off";
  const pick = (strategy) => {
    if (disabled || state.phase !== "ready") return;
    if (strategy === "off") {
      if (state.enabled) dispatch({ type: "toggle" });
      return;
    }
    if (!state.enabled) dispatch({ type: "toggle" });
    if (state.strategy !== strategy) dispatch({ type: "select", strategy });
  };
  return (
    <div className="policy-select" role="group" aria-label="Protection strategy">
      {[["off", "Off"], ["repay", "Auto repay"], ["topUp", "Auto top-up"]].map(([value, label]) => (
        <button key={value} type="button" aria-pressed={selected === value} disabled={disabled} onClick={() => pick(value)}>
          {label}
        </button>
      ))}
    </div>
  );
}

function Stats({ values }) {
  return (
    <div className="protection-stats">
      {values.map(([label, value, unit]) => (
        <div key={label}>
          <span>{label}</span>
          <strong>{value} <small>{unit}</small></strong>
        </div>
      ))}
    </div>
  );
}

const demoAmount = (value) => value.toLocaleString("en-US", { maximumFractionDigits: 12 });

function demoStatus({ phase, topUp, position }) {
  const spent = `${topUp ? "≈" : ""}${demoAmount(position.spent)} ${topUp ? "ETH added" : "rUSD repaid"}`;
  if (phase === "ready") return "Not started.";
  if (phase === "dropped" || phase === "detected") return "Processing…";
  if (phase === "requested") {
    if (position.callbackCount === 0) return "Processing…";
    return `Processing… ${position.callbackCount} spending callbacks · ${spent} · continuing toward 2.00`;
  }
  if (phase === "recovered") {
    return `Demo complete · ${spent}. ${topUp ? "Debt unchanged; " : ""}health factor reached 2.00 in ${position.callbackCount} spending callbacks.`;
  }
  if (phase === "exhausted") {
    return `Demo stopped · Reserve exhausted at ${position.health.toFixed(2)}; target 2.00 not reached. ${spent}. No fallback to the other reserve.`;
  }
  return "Demo skipped · Protection skipped. Spending is off. Reserves untouched. callback fees may still apply.";
}

function AccountAction({ view, running, dispatch }) {
  if (view === "unarmed") return null;
  const completed = view === "recovered" || view === "stopped";
  return (
    <div className="account-actions">
      <button
        className="primary-button account-simulate"
        disabled={running}
        onClick={() => dispatch({ type: completed ? "reset" : "start" })}
      >
        <Icon name={completed ? "reset" : "bolt"} size={15} />
        {running ? "Simulating…" : completed ? "Reset demo" : "Simulate price drop"}
      </button>
    </div>
  );
}

export function DemoDashboard({ state, dispatch }) {
  const { phase, strategy } = state;
  const view = demoView(state);
  const topUp = strategy === "topUp";
  const position = positionFor(phase, strategy, state.funded, state.callbacks);
  const running = view === "triggered";
  const policyLine = !state.enabled
    ? "Spending off."
    : topUp ? "Add collateral · uses ETH." : "Reduce debt · uses rUSD.";
  return (
    <>
      <PositionCard
        market="Test market · ETH / rUSD"
        marketNote={MARKET_NOTE}
        score={position.health.toFixed(2)}
        status={viewBadge[view]}
        risk={view === "triggered" || view === "stopped"}
        recovered={view === "recovered"}
        scale={position.health}
        collateral={demoAmount(position.collateral)}
        collateralUnit="ETH"
        collateralNote={`$${(position.collateral * position.price).toFixed(2)} · 80% liquidation threshold`}
        debt={position.debt.toFixed(2)}
        debtUnit="rUSD"
        action={<AccountAction view={view} running={running} dispatch={dispatch} />}
      />
      <div className="policy-reserve">
        <section className="dash-block" aria-labelledby="protection-title">
          <h2 id="protection-title">Policy</h2>
          <PolicySelect state={state} dispatch={dispatch} disabled={phase !== "ready"} />
          <p className="block-line">{policyLine}</p>
          <Stats values={[
            ["Trigger at or below", "1.30", "HF"],
            topUp ? ["Top-up per action", "0.00025", "ETH"] : ["Repay per action", "0.25", "rUSD"],
            ["Recovery target", "2.00", "HF"],
          ]} />
        </section>
        <section className="dash-block" aria-labelledby="reserve-title">
          <h2 id="reserve-title">Reserve</h2>
          <DemoFunding
            key={strategy}
            state={state}
            dispatch={dispatch}
            reserve={demoAmount(topUp ? position.collateralReserve : position.reserve)}
            note="Demo reserve. No wallet transaction."
            showDeposit={state.enabled}
          />
        </section>
      </div>
      <section className="dash-block" aria-labelledby="activity-title" data-reveal="quick" data-delay="70">
        <div className="section-heading">
          <h2 id="activity-title">Status <span className="subtle-badge">Demo</span></h2>
          <Link className="text-button" to="/docs#reactive-loop">How it works <Icon name="arrow" size={14} /></Link>
        </div>
        <p className="block-line" role="status" aria-live="polite" aria-atomic="true" aria-busy={running || undefined}>
          {running && <span className="status-spinner" aria-hidden="true" />}
          {demoStatus({ phase, topUp, position, elapsed: state.elapsed })}
        </p>
      </section>
    </>
  );
}

function LiveSource({ source, onChange }) {
  return (
    <div className="policy-select source-switch" role="group" aria-label="Live source">
      {[["market", "Test market"], ["aave", "Aave"]].map(([value, label]) => (
        <button key={value} type="button" aria-pressed={source === value} onClick={() => onChange(value)}>
          {label}
        </button>
      ))}
    </div>
  );
}

function GateNotice({ gate, copy, onRetry, retrying, onSwitch, switching, switchError }) {
  if (gate === "ready" || gate === "disconnected" || !copy) return null;
  return (
    <section className="live-notice" role="status">
      <h2>{copy}</h2>
      {gate === "wrong-network" && (
        <button className="primary-button" disabled={switching} onClick={onSwitch}>
          {switching ? "Check your wallet…" : "Switch network"}
        </button>
      )}
      {gate === "error" && (
        <button className="secondary-button" disabled={retrying} onClick={onRetry}>
          {retrying ? "Retrying…" : "Retry reads"}
        </button>
      )}
      {switchError && gate === "wrong-network" && (
        <p className="wallet-error">Network switch failed or was declined.</p>
      )}
    </section>
  );
}

function TestMarketLive({ deployment }) {
  const addresses = deployment.addresses;
  const { address, isConnected, chainId } = useConnection();
  const switchChain = useSwitchChain();
  const enabled = isConnected && chainId === BASE_CHAIN_ID;
  const options = { enabled, refetchInterval: 15000, retry: 1, staleTime: 0 };
  const position = useQuery({
    queryKey: liveQueryKey(address, deployment),
    queryFn: () => readPosition(address, deployment),
    ...options,
  });
  const protection = useQuery({
    queryKey: protectionQueryKey(deployment),
    queryFn: () => readProtection(deployment),
    ...options,
  });
  const balance = useQuery({
    queryKey: gasQueryKey(deployment),
    queryFn: () => lasnaClient.getBalance({ address: addresses.reactive }),
    ...options,
  });
  const gate = liveGate({
    isConnected,
    chainId,
    isPending: position.isPending,
    isError: position.isError,
    data: position.data,
  });
  const data = ["ready", "empty"].includes(gate) ? position.data : null;
  const callback = enabled && !protection.isError ? protection.data : null;
  const protectionState = protectionFor(address, callback);
  const ownProtection = ["configured", "empty-reserve", "disabled"].includes(protectionState);
  const risk = !!data && data.debt > 0n && (ownProtection && deployment.version === 2
    ? data.health <= callback.threshold
    : data.health < (ownProtection ? callback.threshold : 10n ** 18n));
  const topUp = ownProtection && callback.action === 2;
  const status = !data ? "Live · no data"
    : gate === "empty" ? "No position"
    : data.debt === 0n ? "Debt-free position"
    : risk ? "Position at risk"
    : ownProtection ? "Above protection threshold" : "Protection threshold unknown";
  const actionLabel = !ownProtection ? "Action unavailable"
    : callback.action === 0 ? "Spending off"
    : callback.action === 1 ? "Auto repay"
    : callback.action === 2 ? "Auto top-up" : "Action unavailable";
  const policyLine = !enabled
    ? "Connect on Base Sepolia to read this callback."
    : protectionState === "unavailable"
      ? (protection.isPending ? "Reading callback configuration…" : "Callback configuration unavailable.")
      : protectionState === "unconfigured"
        ? "This callback is configured for another wallet."
        : protectionState === "empty-reserve"
          ? (topUp ? "Your ETH protection reserve is empty." : "Your callback reserve is empty.")
          : protectionState === "disabled"
            ? "Protection spending is off on-chain."
            : deployment.version === 2
              ? `Recovery target: ${units(callback.targetHealth, 2)} HF · Cycle state: ${callback.recoveryActive === true ? "active" : callback.recoveryActive === false ? "idle" : "unavailable"}. This does not verify subscription health.`
              : "This does not verify subscription health.";
  const notices = {
    "wrong-network": "Switch to Base Sepolia",
    loading: "Reading your position",
    error: "Position unavailable",
    empty: "No lending position",
  };
  const refresh = () => { position.refetch(); protection.refetch(); balance.refetch(); };
  const history = deployment === LIVE_DEPLOYMENT && deployment.version === 2
    ? " One historical V2 TopUp cycle is verified: three spends reached HF 2.00, then a Healthy skip. This is not a current delivery status for your wallet."
    : "";
  return (
    <>
      <GateNotice
        gate={gate}
        copy={notices[gate]}
        onRetry={refresh}
        retrying={position.isFetching}
        onSwitch={() => switchChain.mutate({ chainId: BASE_CHAIN_ID })}
        switching={switchChain.isPending}
        switchError={switchChain.error}
      />
      <PositionCard
        market="Test market · ETH / rUSD"
        marketNote={MARKET_NOTE}
        score={!data || gate === "empty" ? "No data" : healthText(data)}
        status={status}
        risk={risk}
        scale={data && data.debt > 0n ? Number(data.health > 3n * 10n ** 18n ? 3n * 10n ** 18n : data.health) / 1e18 : undefined}
        collateral={units(data?.collateral, 6)}
        collateralUnit="ETH"
        collateralNote={data ? `$${units((data.collateral * data.price) / 10n ** 18n, 2)} · mock oracle` : null}
        debt={data ? (data.debt === 0n ? "No debt" : units(data.debt)) : "—"}
        debtUnit={data && data.debt > 0n ? "rUSD" : ""}
      />
      <div className="policy-reserve">
      <section className="dash-block" aria-labelledby="protection-title">
        <h2 id="protection-title">Policy</h2>
        <span className="selected-strategy">{actionLabel}</span>
        <p className="block-line">{policyLine}</p>
        <Stats values={[
          [deployment.version === 2 ? "Trigger at or below" : "Trigger below", ownProtection ? units(callback.threshold, 2) : "—", "HF"],
          [topUp ? "Top-up per action" : "Repay per action", ownProtection ? units(topUp ? callback.topUpAmount : callback.repayAmount, 6) : "—", topUp ? "ETH" : "rUSD"],
        ]} />
      </section>
      <section className="dash-block" aria-labelledby="reserve-title">
        <h2 id="reserve-title">Reserve</h2>
        <div className="reserve-funding">
          <div>
            <span className="reserve-label">{topUp ? "ETH protection reserve" : "rUSD repayment reserve"}</span>
            <strong>{ownProtection ? units(topUp ? callback.collateralReserveBalance : callback.reserve, 6) : "—"} <small>{topUp ? "ETH" : "rUSD"}</small></strong>
          </div>
          <button type="button" className="primary-button" disabled aria-describedby="live-deposit-note">Deposit funds</button>
        </div>
        <p id="live-deposit-note" className="block-line">Deposits are unavailable in read-only Live.</p>
        <Stats values={[[
          "Callback gas · separate",
          ownProtection ? units(callback.callbackGasBalance, 6) : "—",
          "ETH",
        ]]} />
      </section>
      </div>
      <section className="dash-block live-activity" aria-labelledby="activity-title">
        <h2 id="activity-title">Status</h2>
        <p className="block-line">
          Current delivery unverified. Lasna gas {enabled && !balance.isError ? units(balance.data) : "—"} lREACT. Live activity is not indexed yet.{history}
          {data ? ` Base block ${data.blockNumber.toString()} · fetched ${new Date(position.dataUpdatedAt).toLocaleTimeString()} · polls every 15s.` : ""}
        </p>
        <div className="inline-links">
          <a href={`https://sepolia.basescan.org/address/${addresses.callback}`} target="_blank" rel="noreferrer">Base callback <Icon name="external" size={13} /></a>
          <a href={`https://lasna.reactscan.net/address/${addresses.reactive}`} target="_blank" rel="noreferrer">Lasna guard <Icon name="external" size={13} /></a>
          <Link to="/docs#deployment">Deployment status <Icon name="arrow" size={13} /></Link>
        </div>
        {data && (
          <button className="text-button" disabled={position.isFetching || protection.isFetching || balance.isFetching} onClick={refresh}>
            <Icon name="reset" size={13} />
            {position.isFetching ? "Refreshing…" : "Refresh"}
          </button>
        )}
      </section>
    </>
  );
}

function AaveLive() {
  const { address, isConnected, chainId } = useConnection();
  const switchChain = useSwitchChain();
  const enabled = isConnected && chainId === BASE_CHAIN_ID;
  const account = useQuery({
    queryKey: aaveQueryKey(address),
    queryFn: () => readAaveAccount(address),
    enabled,
    refetchInterval: 15000,
    retry: 1,
    staleTime: 0,
  });
  const gate = liveGate({
    isConnected,
    chainId,
    isPending: account.isPending,
    isError: account.isError,
    data: account.data && { collateral: account.data.totalCollateralBase, debt: account.data.totalDebtBase },
  });
  const data = ["ready", "empty"].includes(gate) ? account.data : null;
  const protectable = gate === "ready" && aaveCanProtect(data);
  const noDebt = gate === "ready" && !!data && !aaveCanProtect(data);
  const risk = protectable && data.healthFactor < 10n ** 18n;
  const score = !data || gate === "empty" ? "No data" : aaveHealthText(data);
  const status = !data ? "Live · no data"
    : gate === "empty" ? "No position"
    : noDebt ? "No debt"
    : risk ? "At risk" : "Open position";
  const notices = {
    "wrong-network": "Switch to Base Sepolia",
    loading: "Reading Aave account",
    error: "Aave account unavailable",
    empty: "No Aave position",
  };
  const policyLine = noDebt
    ? "No debt. This position cannot be protected."
    : protectable
      ? "No Retive policy is attached."
      : "No policy read.";
  return (
    <>
      <GateNotice
        gate={gate}
        copy={notices[gate]}
        onRetry={() => account.refetch()}
        retrying={account.isFetching}
        onSwitch={() => switchChain.mutate({ chainId: BASE_CHAIN_ID })}
        switching={switchChain.isPending}
        switchError={switchChain.error}
      />
      <PositionCard
        market="Aave V3 · Base Sepolia"
        marketNote={`Read-only Pool ${AAVE_POOL}. Retive does not protect this market.`}
        score={score}
        status={status}
        risk={risk}
        scale={protectable ? Number(data.healthFactor > 3n * 10n ** 18n ? 3n * 10n ** 18n : data.healthFactor) / 1e18 : undefined}
        collateral={data && gate !== "empty" ? formatBaseUsd(data.totalCollateralBase) : "—"}
        collateralUnit={data && gate !== "empty" ? "USD" : ""}
        debt={!data || gate === "empty" ? "—" : noDebt ? "No debt" : formatBaseUsd(data.totalDebtBase)}
        debtUnit={protectable ? "USD" : ""}
        extra={data && gate === "ready" && (
          <div className="hero-metric">
            <span>Liquidation threshold</span>
            <strong>{formatThresholdBps(data.currentLiquidationThreshold)}</strong>
          </div>
        )}
      />
      <div className="policy-reserve">
        <section className="dash-block" aria-labelledby="protection-title">
          <h2 id="protection-title">Policy</h2>
          <p className="block-line">{policyLine}</p>
        </section>
        <section className="dash-block" aria-labelledby="reserve-title">
          <h2 id="reserve-title">Reserve</h2>
          <p className="block-line">No Retive reserve for this market.</p>
        </section>
      </div>
      <section className="dash-block live-activity" aria-labelledby="activity-title">
        <h2 id="activity-title">Status</h2>
        <p className="block-line">
          {data
            ? `Base block ${data.blockNumber.toString()} · polls every 15s. Protection loop is not connected.`
            : gate === "wrong-network"
              ? "Reads paused until the wallet is on Base Sepolia."
              : gate === "error"
                ? "Previous values stay hidden until a fresh read succeeds."
                : gate === "loading"
                  ? "Reading Aave account."
                  : "Connect on Base Sepolia to read this Aave position."}
        </p>
        <div className="inline-links">
          <a href={`https://sepolia.basescan.org/address/${AAVE_POOL}`} target="_blank" rel="noreferrer">Aave Pool <Icon name="external" size={13} /></a>
        </div>
        {data && (
          <button className="text-button" disabled={account.isFetching} onClick={() => account.refetch()}>
            <Icon name="reset" size={13} />
            {account.isFetching ? "Refreshing…" : "Refresh"}
          </button>
        )}
      </section>
    </>
  );
}

export function LiveDashboard({ deployment = LIVE_DEPLOYMENT, source: initialSource = "aave" }) {
  const [source, setSource] = useState(initialSource);
  return (
    <>
      <LiveSource source={source} onChange={setSource} />
      {source === "aave" ? <AaveLive /> : <TestMarketLive deployment={deployment} />}
    </>
  );
}

export default function Dashboard({ mode, state, dispatch, deployment = LIVE_DEPLOYMENT, source }) {
  const revealRef = useReveal(mode);
  return (
    <main id="main-content" className="dashboard-page" tabIndex={-1} ref={revealRef}>
      <div className="page-heading" data-reveal="quick">
        <h1>A position with peace of mind.</h1>
      </div>
      {mode === "demo" ? (
        <DemoDashboard state={state} dispatch={dispatch} />
      ) : (
        <LiveDashboard deployment={deployment} source={source} />
      )}
    </main>
  );
}
