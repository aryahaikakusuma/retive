import assert from "node:assert/strict";
import { readPosition, readProtection, lasnaClient } from "../src/wallet.js";
import { LIVE_DEPLOYMENT } from "../src/live.js";

// Public RPC reads only. This smoke check does not connect a wallet or send transactions.
const config = await readProtection();
assert.equal(config.version, 2);
assert.equal(config.collateralReserve.toLowerCase(), LIVE_DEPLOYMENT.addresses.collateralVault.toLowerCase());
const [position, lasnaGas] = await Promise.all([
  readPosition(config.protectedUser),
  lasnaClient.getBalance({ address: LIVE_DEPLOYMENT.addresses.reactive }),
]);
console.log(JSON.stringify({ deployment: 2, config, position, lasnaGas },
  (_, value) => typeof value === "bigint" ? value.toString() : value, 2));
console.log("PASS: production V2 read functions returned position, configuration, vault reserve, and both execution balances. Reads are snapshots, not recovery proof.");
