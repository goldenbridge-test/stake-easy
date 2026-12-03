import { useWalletAccount } from '../hooks/useWalletAccount';

type Props = { variant?: 'desktop' | 'mobile' };

// Same classes as the original navbar buttons
const BUTTON_CLASSES = {
  desktop: 'bg-gold hover:bg-gold-hover text-white px-6 py-2 rounded-md font-heading font-semibold transition shadow-sm disabled:opacity-60',
  mobile: 'w-full py-3 rounded-lg bg-gold text-white font-bold disabled:opacity-60',
};

const shortAddress = (address: string) => `${address.slice(0, 6)}…${address.slice(-4)}`;

const WalletButton = ({ variant = 'desktop' }: Props) => {
  const { account, isSepolia, error, connecting, connect } = useWalletAccount();

  // Connected on Sepolia: the click does nothing, full address on hover
  const isReady = !!account && isSepolia;
  // Connected on another network: clicking asks MetaMask to switch to Sepolia
  const wrongNetwork = !!account && !isSepolia;
  const hint = error ?? (wrongNetwork ? 'Réseau incorrect : cliquez pour passer sur Sepolia.' : null);

  return (
    <div className={variant === 'desktop' ? 'relative' : 'flex flex-col gap-1'}>
      <button
        type="button"
        onClick={isReady ? undefined : connect}
        disabled={connecting}
        title={account ?? undefined}
        className={`${BUTTON_CLASSES[variant]} ${isReady ? 'cursor-default' : ''}`}
      >
        {account ? shortAddress(account) : 'Connect Wallet'}
      </button>
      {hint && (
        <p
          role="status"
          className={variant === 'desktop'
            ? 'absolute right-0 top-full mt-1 text-xs text-red-600 whitespace-nowrap'
            : 'text-sm text-red-600 text-center'}
        >
          {hint}
        </p>
      )}
    </div>
  );
};

export default WalletButton;
