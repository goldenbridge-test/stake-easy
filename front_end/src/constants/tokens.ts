import { GOLDEN_TOKEN_ADDRESS } from './staking';

// Decimals, balance and price are not listed here: they are read from the contracts.
// Tokens offered on /staking. The TokenFarm accepts others (allowedTokens), but only GLD is shown for now.
export const SUPPORTED_TOKENS = [
  {
    symbol: 'GLD',
    name: 'Golden Token',
    address: GOLDEN_TOKEN_ADDRESS,
    iconColor: 'bg-gold'
  },
];
