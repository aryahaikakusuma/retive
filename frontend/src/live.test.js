import test from "node:test";
import assert from "node:assert/strict";
import { maxUint256, parseEther } from "viem";
import {
  BASE_CHAIN_ID,
  V1_DEPLOYMENT,
  V2_DEPLOYMENT,
  LIVE_DEPLOYMENT,
  gasQueryKey,
  protectionQueryKey,
  AAVE_POOL,
  aaveCanProtect,
  aaveHealthText,
  aaveQueryKey,
  formatBaseUsd,
  formatThresholdBps,
  healthText,
  liveGate,
  liveQueryKey,
  protectionFor,
  units,
} from "./live.js";
import { demoReducer, initialState, positionFor } from "./demo.js";
import { readAaveAccount, readProtection } from "./wallet.js";
import { readFileSync } from "node:fs";
import { V2_PROOF } from "./proof.js";

test("default Live deployment and all historical links match verified V2 evidence", () => {
  const proof = JSON.parse(readFileSync(new URL("../../contracts/docs/v2-top-up-proof.json", import.meta.url), "utf8"));
  assert.equal(LIVE_DEPLOYMENT, V2_DEPLOYMENT);
  assert.equal(LIVE_DEPLOYMENT.version, 2);
  for (const [name, address] of Object.entries(V2_DEPLOYMENT.addresses)) {
    assert.equal(address, proof.addresses[name]);
    assert.notEqual(address, V1_DEPLOYMENT.addresses[name]);
  }
  assert.equal(V2_PROOF.trigger, proof.trigger.transactionHash);
  assert.equal(V2_PROOF.steps.length, proof.cycles.length);
  V2_PROOF.steps.forEach((step, index) => {
    assert.equal(step.reaction, proof.cycles[index].reaction.transactionHash);
    assert.equal(step.callback, proof.cycles[index].callback.transactionHash);
  });
  assert.notDeepEqual(gasQueryKey(V1_DEPLOYMENT), gasQueryKey());
  assert.notDeepEqual(protectionQueryKey(V1_DEPLOYMENT), protectionQueryKey());
});

const address = "0x9fBd7E89deCa5480619518f7cAd793E5c6FAbb53";
const other = "0x0000000000000000000000000000000000000001";
const data = {
  collateral: parseEther("0.001"),
  debt: parseEther("1"),
  health: parseEther("1.6"),
};
const connected = {
  isConnected: true,
  chainId: BASE_CHAIN_ID,
  isPending: false,
  isError: false,
  data,
};

test("live gating rejects disconnected and wrong-network cached values", () => {
  assert.equal(liveGate({ ...connected, isConnected: false }), "disconnected");
  assert.equal(liveGate({ ...connected, chainId: 1 }), "wrong-network");
  assert.equal(liveGate(connected), "ready");
});
test("failed refresh takes priority over previously successful cached data", () => {
  assert.equal(liveGate({ ...connected, isError: true }), "error");
  assert.equal(
    liveGate({ ...connected, data: undefined, isPending: true }),
    "loading",
  );
  assert.equal(liveGate({ ...connected, data: undefined }), "loading");
});
test("empty positions and collateral-only positions remain distinct", () => {
  assert.equal(
    liveGate({ ...connected, data: { collateral: 0n, debt: 0n } }),
    "empty",
  );
  assert.equal(
    liveGate({ ...connected, data: { ...data, debt: 0n } }),
    "ready",
  );
});
test("health handles uint256 max and debt-free positions without overflow", () => {
  assert.equal(healthText(data), "1.60");
  assert.equal(healthText({ ...data, health: parseEther("1.299999") }), "1.29");
  assert.equal(
    healthText({ ...data, debt: 0n, health: maxUint256 }),
    "No debt",
  );
  assert.equal(healthText(), "—");
});
test("reserve attribution requires the actual configured user", () => {
  const callback = { protectedUser: address, reserve: parseEther("0.5") };
  assert.equal(protectionFor(address.toLowerCase(), callback), "configured");
  assert.equal(protectionFor(other, callback), "unconfigured");
  assert.equal(protectionFor(undefined, callback), "unconfigured");
  assert.equal(
    protectionFor(address, { ...callback, reserve: 0n }),
    "empty-reserve",
  );
  assert.equal(protectionFor(address), "unavailable");
});
test("V2 reserves follow the selected action, never fallback to another asset", () => {
  const callback = { version: 2, protectedUser: address, reserve: parseEther("0.5"), action: 2, collateralReserveBalance: 0n };
  assert.equal(protectionFor(address, callback), "empty-reserve");
  assert.equal(protectionFor(address, { ...callback, collateralReserveBalance: 1n }), "configured");
  assert.equal(protectionFor(address, { ...callback, collateralReserveBalance: undefined }), "unavailable");
  assert.equal(protectionFor(address, { ...callback, action: 0 }), "disabled");
  assert.equal(protectionFor(address, { ...callback, action: 99 }), "unavailable");
});

test("deployment identity isolates every live position and configuration cache", () => {
  const v2 = { version: 2, addresses: { ...V1_DEPLOYMENT.addresses, lending: other, callback: other } };
  assert.notDeepEqual(liveQueryKey(address, V1_DEPLOYMENT), liveQueryKey(address, v2));
  assert.notDeepEqual(protectionQueryKey(V1_DEPLOYMENT), protectionQueryKey(v2));
});

test("V2 configuration and vault reads use the same block and reject failed reserve reads", async () => {
  const v2 = { version: 2, addresses: V1_DEPLOYMENT.addresses };
  const values = { protectedUser: address, threshold: parseEther("1.3"), repayAmount: parseEther("0.25"), reserve: parseEther("0.5"), action: 2, topUpAmount: parseEther("0.00025"), collateralReserve: other, configurationBlock: 50n, targetHealth: parseEther("2"), recoveryActive: true };
  const calls = [];
  const client = {
    getBlockNumber: async () => 100n,
    readContract: async (call) => { calls.push(call); return call.address === other ? 123n : values[call.functionName]; },
    getBalance: async (call) => { calls.push(call); return 456n; },
  };
  const result = await readProtection(v2, client);
  assert.equal(result.collateralReserveBalance, 123n);
  assert.equal(result.callbackGasBalance, 456n);
  assert.equal(result.action, 2);
  assert.equal(result.targetHealth, parseEther("2"));
  assert.equal(result.recoveryActive, true);
  assert.ok(calls.every((call) => call.blockNumber === 100n));
  await assert.rejects(() => readProtection(v2, { ...client, readContract: async (call) => {
    if (call.address === other) throw new Error("vault unavailable");
    return values[call.functionName];
  } }), /vault unavailable/);
  const legacy = await readProtection(V1_DEPLOYMENT, client);
  assert.equal(legacy.action, 1);
  assert.equal(legacy.collateralReserveBalance, undefined);
});

test("Aave account data uses 8-decimal USD, basis-point thresholds, and an unprotectable zero-debt health", () => {
  assert.equal(AAVE_POOL, "0x8bAB6d1b75f19e9eD9fCe8b9BD338844fF79aE27");
  assert.equal(formatBaseUsd(150000000000n), "1500");
  assert.equal(formatBaseUsd(100000000n), "1");
  assert.equal(formatBaseUsd(1n), "<0.01");
  assert.equal(formatBaseUsd(undefined), "—");
  assert.equal(formatThresholdBps(8000n), "80%");
  assert.equal(formatThresholdBps(8250n), "82.5%");
  const debtFree = { totalCollateralBase: 50000000000n, totalDebtBase: 0n, healthFactor: maxUint256 };
  assert.equal(aaveHealthText(debtFree), "No debt");
  assert.equal(aaveCanProtect(debtFree), false);
  const open = { totalDebtBase: 100000000000n, healthFactor: parseEther("1.44") };
  assert.equal(aaveHealthText(open), "1.44");
  assert.equal(aaveCanProtect(open), true);
  assert.equal(aaveQueryKey(address)[2], AAVE_POOL);
  assert.notDeepEqual(aaveQueryKey(address), aaveQueryKey(other));
});

test("Aave getUserAccountData is read at one block and keeps the four account fields", async () => {
  const calls = [];
  const client = {
    getBlockNumber: async () => 77n,
    readContract: async (call) => {
      calls.push(call);
      return [150000000000n, 0n, 10n, 8000n, 7000n, maxUint256];
    },
  };
  const result = await readAaveAccount(address, client);
  assert.equal(calls.length, 1);
  assert.equal(calls[0].address, AAVE_POOL);
  assert.equal(calls[0].functionName, "getUserAccountData");
  assert.deepEqual(calls[0].args, [address]);
  assert.equal(calls[0].blockNumber, 77n);
  assert.deepEqual(result, {
    totalCollateralBase: 150000000000n,
    totalDebtBase: 0n,
    currentLiquidationThreshold: 8000n,
    healthFactor: maxUint256,
    blockNumber: 77n,
  });
});

test("formatting preserves bigint precision and does not round small balances to zero", () => {
  assert.equal(
    units(parseEther("12345678901234567890.123456")),
    "12345678901234567890.1234",
  );
  assert.equal(units(parseEther("0.001"), 6), "0.001");
  assert.equal(units(0n), "0");
  assert.equal(units(1n), "<0.0001");
  assert.equal(units(undefined), "—");
});
test("live query identity includes chain and wallet; demo cannot mutate live data", () => {
  assert.notDeepEqual(liveQueryKey(address), liveQueryKey(other));
  assert.deepEqual(liveQueryKey(address), liveQueryKey(address.toLowerCase()));
  assert.equal(liveQueryKey(address)[1], BASE_CHAIN_ID);
  const snapshot = { ...data };
  let state = demoReducer(initialState, { type: "start" });
  for (let i = 0; i < 3; i++) state = demoReducer(state, { type: "advance" });
  assert.equal(positionFor(state.phase, state.strategy, state.funded, state.callbacks).debt, 0.75);
  assert.deepEqual(data, snapshot);
});
