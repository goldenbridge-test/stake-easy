import networkMap from '../chain-info/map.json';
import GoldenPEFundArtifact from '../chain-info/GoldenPEFund.json';

// Brownie prepends each new deployment to map.json, so index [0] is the latest
// Sepolia deployment (confirmed via git history of map.json, see commit 9a0d6d4).
const sepoliaPEFunds: string[] = (networkMap as any)["11155111"]?.GoldenPEFund || [];
// Hardcoded fallback = latest known deployment, only used if the map.json lookup fails
export const PEFUND_ADDRESS = sepoliaPEFunds[0] || "0x99CB8188B5FAC5591690692D7C3f1B47fcBB040b";

// ABI from the Brownie-generated artifact
export const PEFUND_ABI = GoldenPEFundArtifact.abi;

// Block of the first deposit ever made in each known fund, where the history stops reading.
// This is NOT the deployment block: this fund was deployed at block 10788731 (2026-05-04) and stayed
// empty until its first deposit. Checked on-chain: no Deposit or Withdraw event before it, and
// highWaterMark was still 0 one block earlier. Skipping the empty blocks saves 65% of the requests.
// REVIEW AFTER A REDEPLOYMENT: add a line for the new address with the block of its first deposit
// (or its deployment block while it has none). A value that is too high would hide operations.
// For an address missing here, the history only covers the recent blocks.
const FIRST_DEPOSIT_BLOCKS: Record<string, number> = {
  '0x99cb8188b5fac5591690692d7c3f1b47fcbb040b': 11865396, // 2026-10-07
};
export const PEFUND_FIRST_DEPOSIT_BLOCK: number | null = FIRST_DEPOSIT_BLOCKS[PEFUND_ADDRESS.toLowerCase()] ?? null;
