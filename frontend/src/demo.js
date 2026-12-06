// A deterministic UI preview, not a network listener or a transaction sender.
export const DEMO_TIMING = { detected: 850, requested: 1750, complete: 2800, callback: 1050 };
export const initialState = {
  phase: "ready", enabled: true, strategy: "repay", elapsed: null, callbacks: 0,
  funded: { repay: 0, topUp: 0 },
};
const DEMO_WALLET = { repay: 5, topUp: 0.005 };
export const demoWalletBalance = (state) =>
  Number((DEMO_WALLET[state.strategy] - state.funded[state.strategy]).toFixed(6));

// Demo-only amounts; live monetary reads stay bigint. No wallet transaction is made.
export function parseDemoDeposit(value, available) {
  if (typeof value !== "string" || !/^\d+(\.\d{1,6})?$/.test(value.trim())) return null;
  const amount = Number(value);
  return Number.isFinite(amount) && amount > 0 && amount <= available ? amount : null;
}
export const isRunning = (phase) =>
  ["dropped", "detected", "requested"].includes(phase);

export function demoReducer(state, action) {
  switch (action.type) {
    case "start":
      return state.phase === "ready"
        ? { ...state, phase: "dropped", elapsed: null }
        : state;
    case "advance": {
      if (!isRunning(state.phase)) return state;
      if (state.phase !== "requested")
        return { ...state, phase: state.phase === "dropped" ? "detected" : "requested" };
      if (!state.enabled) return { ...state, phase: "paused" };
      const callbacks = state.callbacks + 1;
      const position = positionFor("requested", state.strategy, state.funded, callbacks);
      const available = state.strategy === "topUp" ? position.collateralReserve : position.reserve;
      const phase = position.health >= 2 ? "recovered" : available === 0 ? "exhausted" : "requested";
      return { ...state, phase, callbacks,
        elapsed: phase === "requested" ? null : DEMO_TIMING.requested + callbacks * DEMO_TIMING.callback,
      };
    }
    case "deposit": {
      if (state.phase !== "ready") return state;
      const amount = parseDemoDeposit(action.amount, demoWalletBalance(state));
      if (amount === null) return state;
      return { ...state, funded: { ...state.funded,
        [state.strategy]: Number((state.funded[state.strategy] + amount).toFixed(6)),
      } };
    }
    case "select":
      return state.phase === "ready" && ["repay", "topUp"].includes(action.strategy)
        ? { ...state, strategy: action.strategy }
        : state;
    case "toggle":
      return state.phase === "ready"
        ? { ...state, enabled: !state.enabled }
        : state;
    case "reset":
      return { ...initialState, enabled: state.enabled, strategy: state.strategy ?? "repay" };
    default:
      return state;
  }
}

// Match Solidity's integer rounding, including the final partial top-up in wei.
const WAD = 10n ** 18n;
const ceilDiv = (a, b) => a / b + (a % b === 0n ? 0n : 1n);
const min = (...values) => values.reduce((a, b) => a < b ? a : b);
const fundedWei = (value) => BigInt(Math.round(value * 1e6)) * 10n ** 12n;
export function positionFor(phase, strategy = "repay", funded = initialState.funded,
  callbacks = ["recovered", "exhausted"].includes(phase) ? 3 : 0) {
  const topUp = strategy === "topUp";
  const price = phase === "ready" ? 2000n : 1625n;
  let collateral = 10n ** 15n;
  let debt = WAD;
  let reserve = WAD / 2n + fundedWei(funded.repay);
  let collateralReserve = 5n * 10n ** 14n + fundedWei(funded.topUp);
  let spent = 0n;
  let callbackCount = 0;
  const adjusted = () => collateral * price * 8000n / 10000n;
  const health = () => adjusted() * WAD / debt;
  if (["requested", "recovered", "exhausted"].includes(phase)) {
    for (let i = 0; i < callbacks && health() < 2n * WAD; i++) {
      const available = topUp ? collateralReserve : reserve;
      if (available === 0n) break;
      const needed = topUp
        ? ceilDiv(ceilDiv(2n * debt * 10000n, 8000n), price) - collateral
        : debt - adjusted() / 2n;
      const amount = min(needed, available, topUp ? 25n * 10n ** 13n : WAD / 4n);
      if (topUp) { collateral += amount; collateralReserve -= amount; }
      else { debt -= amount; reserve -= amount; }
      spent += amount;
      callbackCount++;
    }
  }
  const number = (value) => Number(value) / 1e18;
  return { collateral: number(collateral), price: Number(price), debt: number(debt),
    reserve: number(reserve), collateralReserve: number(collateralReserve),
    health: number(health()), spent: number(spent), callbackCount };
}
