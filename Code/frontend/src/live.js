import { formatUnits, maxUint256 } from "viem";

export const BASE_CHAIN_ID = 84532;
export const LASNA_CHAIN_ID = 5318007;
export const ADDRESSES = {
  lending: "0x53D8FC64116cC43A2F2e04E4805bD462dC6D0394",
  token: "0x6F9981238A8A3715f899931CEb19C9106B15d4Fe",
  reactive: "0x53D8FC64116cC43A2F2e04E4805bD462dC6D0394",
  callback: "0x4D1F33ab5d87679C203dF1A5eF0463fb48030E2C",
};

export const V1_DEPLOYMENT = { version: 1, addresses: ADDRESSES };
// Isolated deployment and recovery receipts verified in contracts/docs/V2-RECOVERY-PROOF.md.
// ADDRESSES remains the historical V1 deployment; never mix versions.
export const V2_DEPLOYMENT = {
  version: 2,
  addresses: {
    lending: "0x6Be88456308d2f3E91407485a4aFCda5f5262b4D",
    token: "0x3e154907cbcA2A6B1D1cB8bB82769C6CCcf88989",
    reactive: "0xA41A6D130d6CCB0cC72F8D0FCaC87EB874769192",
    callback: "0xAa8d06A329fc6c4E5277d32ba7E735Cb482D08cA",
    collateralVault: "0x45DD2Dc842CDB84743626FB20258AF06fD65E3d8",
  },
};
export const LIVE_DEPLOYMENT = V2_DEPLOYMENT ?? V1_DEPLOYMENT;
// Aave V3 Pool on Base Sepolia. Read-only. Not a Retive market.
export const AAVE_POOL = "0x8bAB6d1b75f19e9eD9fCe8b9BD338844fF79aE27";
export const aaveQueryKey = (address) => [
  "aave-account", BASE_CHAIN_ID, AAVE_POOL, address?.toLowerCase(),
];
export const protectionQueryKey = (deployment = LIVE_DEPLOYMENT) => [
  "retive-protection", BASE_CHAIN_ID, deployment.version, deployment.addresses.callback,
];
export const gasQueryKey = (deployment = LIVE_DEPLOYMENT) => [
  "retive-lasna-balance", LASNA_CHAIN_ID, deployment.addresses.reactive,
];

// Keep contract arithmetic in bigint units. Truncate only at the display boundary.
export function units(value, precision = 4) {
  if (typeof value !== "bigint") return "—";
  const [whole, fraction = ""] = formatUnits(value, 18).split(".");
  const tail = fraction.slice(0, precision).replace(/0+$/, "");
  if (value > 0n && whole === "0" && !tail)
    return `<0.${"0".repeat(precision - 1)}1`;
  return `${whole}${tail ? `.${tail}` : ""}`;
}

export function liveGate({ isConnected, chainId, isPending, isError, data }) {
  if (!isConnected) return "disconnected";
  if (chainId !== BASE_CHAIN_ID) return "wrong-network";
  // A failed refresh must not silently present the previous snapshot as current.
  if (isError) return "error";
  if (isPending || !data) return "loading";
  if (data.collateral === 0n && data.debt === 0n) return "empty";
  return "ready";
}

export function protectionFor(address, callback) {
  if (!callback) return "unavailable";
  if (
    !address ||
    address.toLowerCase() !== callback.protectedUser.toLowerCase()
  )
    return "unconfigured";
  if (callback.action === 0) return "disabled";
  if (callback.version === 2 && ![1, 2].includes(callback.action)) return "unavailable";
  const reserve = callback.action === 2 ? callback.collateralReserveBalance : callback.reserve;
  if (typeof reserve !== "bigint") return "unavailable";
  return reserve === 0n ? "empty-reserve" : "configured";
}

export function healthText(data) {
  if (!data) return "—";
  if (data.debt === 0n || data.health === maxUint256) return "No debt";
  const scaled = data.health / 10n ** 16n;
  return `${scaled / 100n}.${(scaled % 100n).toString().padStart(2, "0")}`;
}

// Aave base-currency amounts use 8 decimals. Truncate to cents at display only.
export function formatBaseUsd(value) {
  if (typeof value !== "bigint") return "—";
  const [whole, fraction = ""] = formatUnits(value, 8).split(".");
  const tail = fraction.slice(0, 2).replace(/0+$/, "");
  if (value > 0n && whole === "0" && !tail) return "<0.01";
  return `${whole}${tail ? `.${tail}` : ""}`;
}

// Pool returns a collateral-weighted liquidation threshold in basis points.
export function formatThresholdBps(value) {
  if (typeof value !== "bigint") return "—";
  const whole = value / 100n;
  const frac = (value % 100n).toString().padStart(2, "0").replace(/0+$/, "");
  return `${whole}${frac ? `.${frac}` : ""}%`;
}

export function aaveHealthText(data) {
  if (!data) return "—";
  if (data.totalDebtBase === 0n) return "No debt";
  return healthText({ debt: data.totalDebtBase, health: data.healthFactor });
}

// A zero-debt account returns type(uint256).max and cannot be protected.
export function aaveCanProtect(data) {
  return !!data && data.totalDebtBase > 0n && data.healthFactor !== maxUint256;
}

export const liveQueryKey = (address, deployment = LIVE_DEPLOYMENT) => [
  "retive-position",
  BASE_CHAIN_ID,
  deployment.version,
  deployment.addresses.lending,
  address?.toLowerCase(),
];
