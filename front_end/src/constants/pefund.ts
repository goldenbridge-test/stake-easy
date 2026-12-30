import networkMap from '../chain-info/map.json';
import GoldenPEFundArtifact from '../chain-info/GoldenPEFund.json';

// Brownie prepends each new deployment to map.json, so index [0] is the latest
// Sepolia deployment (confirmed via git history of map.json, see commit 9a0d6d4).
const sepoliaPEFunds: string[] = (networkMap as any)["11155111"]?.GoldenPEFund || [];
// Hardcoded fallback = latest known deployment, only used if the map.json lookup fails
export const PEFUND_ADDRESS = sepoliaPEFunds[0] || "0x99CB8188B5FAC5591690692D7C3f1B47fcBB040b";

// ABI from the Brownie-generated artifact
export const PEFUND_ABI = GoldenPEFundArtifact.abi;

// Block of each known deployment: the history has nothing to read before it.
// Add a line after a redeployment; for an unknown address the history only covers the recent blocks.
const DEPLOYMENT_BLOCKS: Record<string, number> = {
  '0x99cb8188b5fac5591690692d7c3f1b47fcbb040b': 10788731, // 2026-05-04
};
export const PEFUND_DEPLOYMENT_BLOCK: number | null = DEPLOYMENT_BLOCKS[PEFUND_ADDRESS.toLowerCase()] ?? null;
