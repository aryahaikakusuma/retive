import test from "node:test";
import assert from "node:assert/strict";
import { demoReducer, initialState, isRunning, positionFor, DEMO_TIMING, parseDemoDeposit, demoWalletBalance } from "./demo.js";

const advance = (state) => demoReducer(state, { type: "advance" });
const position = (state) => positionFor(state.phase, state.strategy, state.funded, state.callbacks);
const finish = (state) => {
  for (let i = 0; i < 10 && isRunning(state.phase); i++) state = advance(state);
  assert.equal(isRunning(state.phase), false);
  return state;
};

test("demo deposits fund only the selected reserve and consume simulated wallet funds", () => {
  let state = demoReducer(initialState, { type: "deposit", amount: "0.75" });
  assert.equal(position(state).reserve, 1.25);
  assert.equal(demoWalletBalance(state), 4.25);
  state = demoReducer(state, { type: "select", strategy: "topUp" });
  state = demoReducer(state, { type: "deposit", amount: "0.001" });
  assert.equal(position(state).collateralReserve, 0.0015);
  assert.equal(position(state).collateral, 0.001);
  assert.equal(position(state).debt, 1);
  assert.equal(position(state).reserve, 1.25);
  assert.equal(demoWalletBalance(state), 0.004);
  state = finish(demoReducer(state, { type: "start" }));
  assert.equal(state.phase, "recovered");
  assert.equal(state.callbacks, 3);
  assert.ok(Math.abs(position(state).collateralReserve - 0.000961538461538461) < 1e-18);
  assert.equal(demoReducer(state, { type: "deposit", amount: "0.001" }), state);
  state = demoReducer(state, { type: "reset" });
  assert.equal(demoWalletBalance(state), 0.005);
  assert.deepEqual(state.funded, initialState.funded);
});

test("demo deposit validation rejects invalid precision, non-finite and over-wallet amounts", () => {
  for (const amount of ["", "0", "-1", "Infinity", "NaN", "1e-3", "0.0000001", "6", "1,000"])
    assert.equal(demoReducer(initialState, { type: "deposit", amount }), initialState);
  assert.equal(parseDemoDeposit("0.000001", 1), 0.000001);
  assert.equal(parseDemoDeposit("0.001", 0.0005), null);
  const state = demoReducer(initialState, { type: "deposit", amount: "5" });
  assert.equal(demoWalletBalance(state), 0);
  assert.equal(demoReducer(state, { type: "deposit", amount: "0.1" }), state);
});

test("repayment starts at exactly 1.30 and continues above trigger to 2.0", () => {
  let state = demoReducer(initialState, { type: "start" });
  assert.equal(position(state).health, 1.3);
  assert.equal(position(state).price, 1625);
  assert.equal(demoReducer(state, { type: "start" }), state);
  assert.equal(demoReducer(state, { type: "toggle" }), state);
  state = advance(advance(state));
  assert.equal(state.phase, "requested");
  state = advance(state);
  assert.equal(state.phase, "requested");
  assert.equal(state.callbacks, 1);
  assert.equal(position(state).debt, 0.75);
  assert.ok(position(state).health > 1.3);
  state = advance(state);
  assert.equal(state.phase, "recovered");
  assert.equal(state.callbacks, 2);
  assert.equal(state.elapsed, DEMO_TIMING.complete + DEMO_TIMING.callback);
  assert.equal(position(state).health, 2);
  assert.equal(position(state).debt, 0.65);
  assert.equal(position(state).reserve, 0.15);
  assert.equal(position(state).collateral, 0.001);
  assert.equal(position(state).collateralReserve, 0.0005);
  assert.equal(advance(state), state);
});

test("Off leaves the position at the trigger without spending", () => {
  let state = demoReducer(initialState, { type: "toggle" });
  state = finish(demoReducer(state, { type: "start" }));
  assert.equal(state.phase, "paused");
  assert.equal(position(state).health, 1.3);
  assert.equal(position(state).reserve, 0.5);
  assert.equal(position(state).debt, 1);
  assert.equal(state.callbacks, 0);
  assert.equal(advance(state), state);
});

test("sample top-up reserve exhausts at 1.95, never claims target or repays debt", () => {
  let state = demoReducer(initialState, { type: "select", strategy: "topUp" });
  state = demoReducer(state, { type: "start" });
  assert.equal(demoReducer(state, { type: "select", strategy: "repay" }), state);
  state = advance(advance(advance(state)));
  assert.equal(position(state).health, 1.625);
  state = advance(state);
  assert.equal(state.phase, "exhausted");
  assert.equal(position(state).health, 1.95);
  assert.equal(position(state).collateral, 0.0015);
  assert.equal(position(state).collateralReserve, 0);
  assert.equal(position(state).debt, 1);
  assert.equal(position(state).reserve, 0.5);
  assert.equal(advance(state), state);
  const reset = demoReducer(state, { type: "reset" });
  assert.equal(reset.strategy, "topUp");
  assert.equal(position(reset).collateralReserve, 0.0005);
  assert.equal(reset.callbacks, 0);
});

test("funded top-up performs three capped steps with a smaller final amount", () => {
  let state = demoReducer(initialState, { type: "select", strategy: "topUp" });
  state = demoReducer(state, { type: "deposit", amount: "0.0001" });
  state = demoReducer(state, { type: "start" });
  state = advance(advance(state));
  let last = position(state);
  for (const health of [1.625, 1.95, 2]) {
    state = advance(state);
    const current = position(state);
    assert.ok(Math.abs(current.health - health) < 1e-12);
    assert.ok(current.collateral - last.collateral <= 0.00025 + 1e-18);
    assert.equal(current.debt, 1);
    assert.equal(current.reserve, 0.5);
    last = current;
  }
  assert.equal(state.phase, "recovered");
  assert.equal(state.callbacks, 3);
  assert.equal(position(state).collateral, 0.001538461538461539);
  assert.equal(advance(state), state);
});

test("reset restores funds and progress while preserving the chosen action and switch", () => {
  const reset = demoReducer({ ...initialState, phase: "recovered", callbacks: 3, elapsed: 4900, enabled: false }, { type: "reset" });
  assert.deepEqual(reset, { ...initialState, enabled: false });
  assert.equal(position(reset).price, 2000);
  assert.equal(position(reset).health, 1.6);
  assert.equal(position(reset).reserve, 0.5);
  assert.equal(advance(reset), reset);
});
