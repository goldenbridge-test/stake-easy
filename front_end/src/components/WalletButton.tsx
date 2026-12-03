import { AlertCircle, AlertTriangle, Info, X } from 'lucide-react';
import { useEffect, useState } from 'react';
import { useWalletAccount } from '../hooks/useWalletAccount';

type Props = { variant?: 'desktop' | 'mobile' };

// Same classes as the original navbar buttons
const BUTTON_CLASSES = {
  desktop: 'bg-gold hover:bg-gold-hover text-white px-6 py-2 rounded-md font-heading font-semibold transition shadow-sm disabled:opacity-60',
  mobile: 'w-full py-3 rounded-lg bg-gold text-white font-bold disabled:opacity-60',
};

const shortAddress = (address: string) => `${address.slice(0, 6)}…${address.slice(-4)}`;

const WRONG_NETWORK_TEXT = 'Réseau incorrect : cliquez pour passer sur Sepolia.';
const AUTO_HIDE_MS = 6000;

// The store only exposes the French text, so refusals (EIP-1193 4001 and -32002) are recognised by it
const REFUSAL_TEXTS = new Set([
  'Connexion refusée dans MetaMask.',
  'Changement de réseau refusé : passez sur Sepolia.',
  'Une demande est déjà ouverte dans MetaMask.',
]);

type MessageKind = 'info' | 'error' | 'warning';

// Same look as the action messages on /invest
const MESSAGE_STYLES: Record<MessageKind, { box: string; text: string; Icon: typeof Info }> = {
  info: { box: 'bg-blue-50 border-blue-200', text: 'text-primary', Icon: Info },
  error: { box: 'bg-red-50 border-red-200', text: 'text-red-600', Icon: AlertCircle },
  warning: { box: 'bg-amber-50 border-amber-200', text: 'text-amber-800', Icon: AlertTriangle },
};

const WalletButton = ({ variant = 'desktop' }: Props) => {
  const { account, chainId, isSepolia, error, connecting, connect, clearError } = useWalletAccount();

  // Connected on Sepolia: the click does nothing, full address on hover
  const isReady = !!account && isSepolia;
  // Connected on another network: clicking asks MetaMask to switch to Sepolia
  const wrongNetwork = !!account && !isSepolia;

  // The wrong-network warning is a state, not an event: once closed (or timed out) it stays hidden
  // for this account/network pair and comes back if the network changes again
  const warningKey = wrongNetwork ? `${account}:${chainId}` : null;
  const [hiddenWarningKey, setHiddenWarningKey] = useState<string | null>(null);

  const message: { kind: MessageKind; text: string } | null = error
    ? { kind: REFUSAL_TEXTS.has(error) ? 'info' : 'error', text: error }
    : warningKey && warningKey !== hiddenWarningKey
      ? { kind: 'warning', text: WRONG_NETWORK_TEXT }
      : null;

  const dismiss = () => {
    if (error) clearError();
    else if (warningKey) setHiddenWarningKey(warningKey);
  };

  // Auto-hide after 6 seconds; restarts when a different message appears
  useEffect(() => {
    if (!message) return;
    const timer = setTimeout(dismiss, AUTO_HIDE_MS);
    return () => clearTimeout(timer);
  }, [message?.text, warningKey]);

  const style = message ? MESSAGE_STYLES[message.kind] : null;

  return (
    <div className={variant === 'desktop' ? 'relative' : 'flex flex-col gap-2'}>
      <button
        type="button"
        onClick={isReady ? undefined : connect}
        disabled={connecting}
        title={account ?? undefined}
        className={`${BUTTON_CLASSES[variant]} ${isReady ? 'cursor-default' : ''}`}
      >
        {account ? shortAddress(account) : 'Connect Wallet'}
      </button>
      {message && style && (
        <div
          role={message.kind === 'error' ? 'alert' : 'status'}
          className={`border rounded-xl p-3 flex items-start gap-2 text-left shadow-sm ${style.box} ${
            variant === 'desktop' ? 'absolute right-0 top-full mt-2 w-72 z-50' : 'w-full'
          }`}
        >
          <style.Icon className={`w-4 h-4 mt-0.5 flex-shrink-0 ${style.text}`} />
          <p className={`text-sm flex-1 ${style.text}`}>{message.text}</p>
          <button
            type="button"
            onClick={dismiss}
            aria-label="Fermer le message"
            className={`flex-shrink-0 opacity-60 hover:opacity-100 transition ${style.text}`}
          >
            <X className="w-4 h-4" />
          </button>
        </div>
      )}
    </div>
  );
};

export default WalletButton;
