/// <reference types="vite/client" />

// MetaMask injects window.ethereum (EIP-1193). Optional: absent when it is not installed.
interface EthereumProvider {
  request<T = unknown>(args: { method: string; params?: unknown[] }): Promise<T>;
  on(event: 'accountsChanged', handler: (accounts: string[]) => void): void;
  on(event: 'chainChanged', handler: (chainId: string) => void): void;
}

interface Window {
  ethereum?: EthereumProvider;
}
