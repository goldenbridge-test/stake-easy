import { PEFUND_ADDRESS } from '../constants/pefund';
import { SEPOLIA_CHAIN_ID } from './useWalletAccount';
import type { FundOperation, FundTokens } from './usePEFundHistory';

// What was already read for one account: every operation between fromBlock and toBlock, without gap.
// Only public blockchain data, kept in this browser so the next visit reads just the new blocks.
export type HistoryCache = {
  fromBlock: number;
  toBlock: number;
  operations: FundOperation[];
  tokens: FundTokens;
};

// The version changes when the stored format does; the contract is part of the key, so a
// redeployment starts from an empty cache
const cacheKey = (account: string) => `pefund-history:v1:${SEPOLIA_CHAIN_ID}:${PEFUND_ADDRESS}:${account}`.toLowerCase();

// Fallback for the current page when the browser refuses localStorage (private mode, quota)
const memory = new Map<string, HistoryCache>();

export const loadHistoryCache = (account: string): HistoryCache | null => {
  const key = cacheKey(account);
  try {
    const stored = localStorage.getItem(key);
    if (stored) {
      const cache: HistoryCache = JSON.parse(stored);
      if (Number.isInteger(cache.fromBlock) && Number.isInteger(cache.toBlock) && Array.isArray(cache.operations) && cache.tokens?.asset) {
        return cache;
      }
    }
  } catch (error) {
    console.warn('Fund history cache not readable:', error);
  }
  return memory.get(key) ?? null;
};

export const saveHistoryCache = (account: string, cache: HistoryCache) => {
  const key = cacheKey(account);
  memory.set(key, cache);
  try {
    localStorage.setItem(key, JSON.stringify(cache));
  } catch (error) {
    console.warn('Fund history cache not saved:', error);
  }
};
