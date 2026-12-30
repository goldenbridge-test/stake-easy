import { GOLDEN_TOKEN_ADDRESS } from './staking';

// Tokens offered on /staking. The TokenFarm accepts others (allowedTokens), but only GLD is shown for now.
export const SUPPORTED_TOKENS = [
  {
    symbol: 'GLD',
    name: 'Golden Token',
    address: GOLDEN_TOKEN_ADDRESS,
    decimals: 18,
    iconColor: 'bg-gold'
  },
];
