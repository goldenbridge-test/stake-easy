// Read-only Sepolia RPC used for the old blocks of the /invest history. MetaMask's own RPC often
// drops them. Change the provider here only; it must accept browser requests (CORS) and keep
// logs and receipts back to the fund's first deposit.
export const HISTORY_RPC_URL = 'https://rpc.sepolia.ethpandaops.io';
// Largest block range this provider accepts in one log request
export const HISTORY_RPC_MAX_BLOCKS = 10000;

// Suggested to MetaMask when Sepolia is missing from its networks
export const WALLET_RPC_URL = 'https://ethereum-sepolia-rpc.publicnode.com';
