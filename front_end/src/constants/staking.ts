import networkMap from '../chain-info/map.json';
import TokenFarmArtifact from '../chain-info/TokenFarm.json';

// Single source of the staking addresses: every other file imports them from here.
// To switch to another deployment, change map.json (or the index below), nothing else.
const SEPOLIA_DEPLOYMENTS = (networkMap as any)["11155111"];

// Brownie prepends each new deployment to map.json, so index [0] is the latest one.
// TokenFarm[0] and GoldenToken[0] go together: TokenFarm[0].goldenToken() is GoldenToken[0].
// No hardcoded fallback on purpose: sending a transaction to an address without a contract
// succeeds and does nothing, so an outdated address would look like a successful stake.
export const TOKEN_FARM_ADDRESS: string = SEPOLIA_DEPLOYMENTS?.TokenFarm?.[0] ?? '';
export const GOLDEN_TOKEN_ADDRESS: string = SEPOLIA_DEPLOYMENTS?.GoldenToken?.[0] ?? '';

// ABI from the Brownie-generated artifact
export const TOKEN_FARM_ABI = TokenFarmArtifact.abi;
