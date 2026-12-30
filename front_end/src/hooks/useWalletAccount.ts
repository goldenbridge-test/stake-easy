import { useSyncExternalStore } from 'react';
import { WALLET_RPC_URL } from '../constants/rpc';

// Shared wallet state for the whole app (navbar button, any page), kept at module level
// so every component reads the same account without a React Provider in App.tsx.
// It only talks to window.ethereum (EIP-1193); no extra dependency.

type Eip1193Provider = {
  request: (args: { method: string; params?: unknown[] }) => Promise<any>;
  on?: (event: string, handler: (...args: any[]) => void) => void;
};

// Typed locally so this file does not depend on a global Window declaration
const getEthereum = (): Eip1193Provider | undefined =>
  (window as unknown as { ethereum?: Eip1193Provider }).ethereum;

export const SEPOLIA_CHAIN_ID = '0xaa36a7';

export type WalletState = {
  account: string | null;
  chainId: string | null;  // lowercase hex, e.g. "0xaa36a7"
  error: string | null;    // short French message shown in the UI, never a popup
  connecting: boolean;
};

let state: WalletState = { account: null, chainId: null, error: null, connecting: false };
const listeners = new Set<() => void>();
let initialized = false;

const setState = (patch: Partial<WalletState>) => {
  state = { ...state, ...patch };
  listeners.forEach((listener) => listener());
};

// Runs once per page load: silent reconnect (no popup) and a single set of MetaMask listeners
const init = () => {
  if (initialized) return;
  initialized = true;
  const ethereum = getEthereum();
  if (!ethereum) return;

  ethereum.request({ method: 'eth_accounts' })
    .then((accounts: string[]) => setState({ account: accounts[0] ?? null }))
    .catch((error) => console.error('Error reading eth_accounts:', error));
  ethereum.request({ method: 'eth_chainId' })
    .then((chainId: string) => setState({ chainId: chainId.toLowerCase() }))
    .catch((error) => console.error('Error reading eth_chainId:', error));

  // MetaMask emits accountsChanged on connect, account switch and disconnect (empty array)
  ethereum.on?.('accountsChanged', (accounts: string[]) => setState({ account: accounts[0] ?? null, error: null }));
  ethereum.on?.('chainChanged', (chainId: string) => setState({ chainId: chainId.toLowerCase(), error: null }));
};

const subscribe = (listener: () => void) => {
  init();
  listeners.add(listener);
  return () => {
    listeners.delete(listener);
  };
};

const getSnapshot = () => state;

// Same switch/add sequence as usePEFund.switchToSepolia, but throws so the caller can tell refusal apart
const switchToSepolia = async (ethereum: Eip1193Provider) => {
  try {
    await ethereum.request({ method: 'wallet_switchEthereumChain', params: [{ chainId: SEPOLIA_CHAIN_ID }] });
  } catch (error: any) {
    // 4902: Sepolia is not configured in MetaMask yet
    if (error?.code !== 4902) throw error;
    await ethereum.request({
      method: 'wallet_addEthereumChain',
      params: [{
        chainId: SEPOLIA_CHAIN_ID,
        chainName: 'Sepolia',
        rpcUrls: [WALLET_RPC_URL],
        nativeCurrency: { name: 'SepoliaETH', symbol: 'ETH', decimals: 18 },
        blockExplorerUrls: ['https://sepolia.etherscan.io'],
      }],
    });
  }
};

// EIP-1193 codes: 4001 = user rejected, -32002 = a request is already pending in MetaMask
const errorMessage = (error: any, step: 'network' | 'account'): string => {
  if (error?.code === -32002) return 'Une demande est déjà ouverte dans MetaMask.';
  if (error?.code === 4001) {
    return step === 'network' ? 'Changement de réseau refusé : passez sur Sepolia.' : 'Connexion refusée dans MetaMask.';
  }
  return 'Connexion impossible (voir la console).';
};

export const connectWallet = async () => {
  const ethereum = getEthereum();
  if (!ethereum) {
    setState({ error: "MetaMask n'est pas installé." });
    return;
  }
  if (state.connecting) return;
  setState({ connecting: true, error: null });
  let step: 'network' | 'account' = 'network';
  try {
    await switchToSepolia(ethereum);
    step = 'account';
    const accounts: string[] = await ethereum.request({ method: 'eth_requestAccounts' });
    const chainId: string = await ethereum.request({ method: 'eth_chainId' });
    setState({ account: accounts[0] ?? null, chainId: chainId.toLowerCase() });
  } catch (error) {
    console.error('Error connecting wallet:', error);
    setState({ error: errorMessage(error, step) });
  } finally {
    setState({ connecting: false });
  }
};

export const clearWalletError = () => setState({ error: null });

export const useWalletAccount = () => {
  const wallet = useSyncExternalStore(subscribe, getSnapshot, getSnapshot);
  return {
    ...wallet,
    isSepolia: wallet.chainId === SEPOLIA_CHAIN_ID,
    connect: connectWallet,
    clearError: clearWalletError,
  };
};
