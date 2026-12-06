import { createConfig, http } from "wagmi";
import { injected } from "wagmi/connectors";
import { baseSepolia } from "wagmi/chains";
import { createPublicClient, defineChain, parseAbi } from "viem";
import { AAVE_POOL, LIVE_DEPLOYMENT, LASNA_CHAIN_ID } from "./live.js";

export const lasna = defineChain({
  id: LASNA_CHAIN_ID,
  name: "Reactive Lasna",
  nativeCurrency: { name: "Lasna REACT", symbol: "lREACT", decimals: 18 },
  rpcUrls: { default: { http: ["https://lasna-rpc.rnk.dev/"] } },
  blockExplorers: {
    default: { name: "Reactscan", url: "https://lasna.reactscan.net" },
  },
  testnet: true,
});
const transport = (url) => http(url, { timeout: 10000, retryCount: 1 });
export const walletConfig = createConfig({
  chains: [baseSepolia, lasna],
  connectors: [injected()],
  transports: {
    [baseSepolia.id]: transport("https://sepolia.base.org"),
    [lasna.id]: transport("https://lasna-rpc.rnk.dev/"),
  },
});
export const baseClient = createPublicClient({
  chain: baseSepolia,
  transport: transport("https://sepolia.base.org"),
});
export const lasnaClient = createPublicClient({
  chain: lasna,
  transport: transport("https://lasna-rpc.rnk.dev/"),
});
const lendingAbi = parseAbi([
  "function positions(address) view returns (uint256 collateral, uint256 debt)",
  "function price() view returns (uint256)",
  "function healthFactor(address) view returns (uint256)",
]);
const aavePoolAbi = parseAbi([
  "function getUserAccountData(address user) view returns (uint256 totalCollateralBase, uint256 totalDebtBase, uint256 availableBorrowsBase, uint256 currentLiquidationThreshold, uint256 ltv, uint256 healthFactor)",
]);
const callbackAbi = parseAbi([
  "function protectedUser() view returns (address)",
  "function threshold() view returns (uint256)",
  "function repayAmount() view returns (uint256)",
  "function reserve() view returns (uint256)",
  "function action() view returns (uint8)",
  "function topUpAmount() view returns (uint256)",
  "function collateralReserve() view returns (address)",
  "function configurationBlock() view returns (uint256)",
  "function targetHealth() view returns (uint256)",
  "function recoveryActive() view returns (bool)",
]);

export async function readAaveAccount(address, client = baseClient) {
  const blockNumber = await client.getBlockNumber();
  const account = await client.readContract({
    address: AAVE_POOL,
    abi: aavePoolAbi,
    functionName: "getUserAccountData",
    args: [address],
    blockNumber,
  });
  return {
    totalCollateralBase: account[0],
    totalDebtBase: account[1],
    currentLiquidationThreshold: account[3],
    healthFactor: account[5],
    blockNumber,
  };
}

export async function readPosition(address, deployment = LIVE_DEPLOYMENT) {
  const blockNumber = await baseClient.getBlockNumber();
  const read = (functionName, args) =>
    baseClient.readContract({
      address: deployment.addresses.lending,
      abi: lendingAbi,
      functionName,
      args,
      blockNumber,
    });
  const [[collateral, debt], price, health] = await Promise.all([
    read("positions", [address]),
    read("price"),
    read("healthFactor", [address]),
  ]);
  return { collateral, debt, price, health, blockNumber };
}

export async function readProtection(deployment = LIVE_DEPLOYMENT, client = baseClient) {
  const blockNumber = await client.getBlockNumber();
  const fields = ["protectedUser", "threshold", "repayAmount", "reserve"];
  if (deployment.version === 2) fields.push("action", "topUpAmount", "collateralReserve", "configurationBlock", "targetHealth", "recoveryActive");
  const values = await Promise.all(fields.map((functionName) => client.readContract({
    address: deployment.addresses.callback, abi: callbackAbi, functionName, blockNumber,
  })));
  const data = Object.fromEntries(fields.map((field, index) => [field, values[index]]));
  if (deployment.version === 1) data.action = 1;
  if (deployment.version === 2) {
    // A failed vault read fails the configuration snapshot; never substitute a demo reserve.
    data.collateralReserveBalance = await client.readContract({
      address: data.collateralReserve, abi: callbackAbi, functionName: "reserve", blockNumber,
    });
  }
  data.callbackGasBalance = await client.getBalance({ address: deployment.addresses.callback, blockNumber });
  return { ...data, version: deployment.version, blockNumber };
}
