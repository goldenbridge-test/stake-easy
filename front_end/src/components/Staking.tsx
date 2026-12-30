import { useEffect, useRef, useState } from 'react';
import { ethers } from 'ethers';
import { SUPPORTED_TOKENS } from "../constants/tokens";
import { 
  AlertTriangle, Wallet, Info, Check, ChevronDown, Coins, 
  ExternalLink, History, X
} from 'lucide-react';
import Navbar from './Navbar';
import Footer from './Footer';
import { StakingHistory, formatRemaining, useWeb3 } from '../hooks/useWeb3';
import { validateAmount } from '../hooks/usePEFund';
import { useWalletAccount } from '../hooks/useWalletAccount';

type Token = (typeof SUPPORTED_TOKENS)[number];

// Values read on-chain for one token; null = not loaded yet or failed read, never a fake zero
type TokenData = {
  decimals: number | null;
  balance: string | null; // in the wallet
  staked: string | null;  // in the TokenFarm
  price: number | null;   // USD
};

// Seconds left at the time of the read. readAt comes from performance.now(), which only measures
// elapsed time: changing the computer's clock does not shorten the cooldown.
type Cooldown = { remaining: number; readAt: number };

const remainingNow = ({ remaining, readAt }: Cooldown) =>
  Math.max(0, remaining - (performance.now() - readAt) / 1000);

const MESSAGE_STYLES = {
  success: 'bg-green-50 border-green-200 text-green-700',
  error: 'bg-red-50 border-red-200 text-red-600',
  info: 'bg-blue-50 border-blue-200 text-primary',
};

const Staking = () => {
  const [amount, setAmount] = useState('');
  const [selectedToken, setSelectedToken] = useState<Token>(SUPPORTED_TOKENS[0]);
  const [isDropdownOpen, setIsDropdownOpen] = useState(false);
  const [isCooldownChecked, setIsCooldownChecked] = useState(false);
  const {
    account,
    loading,
    actionMessage,
    clearActionMessage,
    connectWallet,
    stakeTokens,
    unstakeTokens,
    getTokenDecimals,
    getTokenBalance,
    getStakingBalance,
    getTokenPrice,
    getStakingEvents,
    getUnstakeCooldown,
  } = useWeb3();
  // Shared connection (same as the navbar button)
  const { account: walletAccount, chainId, isSepolia, connecting, connect } = useWalletAccount();
  // chainId is null until MetaMask answers: unknown is not the same as wrong
  const wrongNetwork = !!walletAccount && chainId !== null && !isSepolia;
  const isWalletReady = !!walletAccount && isSepolia;
  // Connected only when useWeb3 holds the same account as the navbar, on Sepolia
  const isConnected = isWalletReady && account?.toLowerCase() === walletAccount.toLowerCase();

  // useWeb3 keeps its own provider, needed to stake: link it whenever the shared wallet is ready.
  // MetaMask does not open here, the site is already authorised.
  const [linking, setLinking] = useState(false);
  const linkWallet = async () => {
    setLinking(true);
    await connectWallet();
    setLinking(false);
  };
  useEffect(() => {
    if (isWalletReady) linkWallet();
  }, [walletAccount, isSepolia]);

  // If the wallet is ready but the link above failed, the click retries it
  const handleConnect = () => (isWalletReady ? linkWallet() : connect());
  // MetaMask is waiting for an answer: a second click would do nothing
  const walletPending = connecting || linking;

  const tokens = SUPPORTED_TOKENS;
  // On-chain values by token address
  const [tokenData, setTokenData] = useState<Record<string, TokenData>>({});
  // True once the first load for the current account is over, even if some reads failed
  const [dataLoaded, setDataLoaded] = useState(false);
  // Grey blocks only while data is really on its way: nothing to wait for without a wallet on Sepolia
  const isLoading = isConnected && !dataLoaded;
  // undefined = loading, null = failed read. Loaded apart from the balances because it is slower
  const [history, setHistory] = useState<StakingHistory | null | undefined>(undefined);
  // By token address: undefined = loading, null = failed read. Unstake is only allowed on a read "0 left"
  const [cooldowns, setCooldowns] = useState<Record<string, Cooldown | null>>({});
  const cooldownRequest = useRef(0);
  const currentAccount = useRef<string | null>(null);

  const loadData = async () => {
    if (!isConnected) return;
    const entries = await Promise.all(tokens.map(async ({ address }) => {
      const [decimals, balance, staked, price] = await Promise.all([
        getTokenDecimals(address),
        getTokenBalance(address),
        getStakingBalance(address),
        getTokenPrice(address),
      ]);
      return [address, { decimals, balance, staked, price }] as const;
    }));
    // The user switched account while these reads were running: drop the old account's values
    if (currentAccount.current !== account) return;
    setTokenData(Object.fromEntries(entries));
    setDataLoaded(true);
  };

  const loadHistory = async () => {
    if (!isConnected) return;
    setHistory(undefined);
    const result = await getStakingEvents(selectedToken.address);
    if (currentAccount.current === account) setHistory(result);
  };

  const loadCooldowns = async () => {
    // Only the latest request counts: an older answer could miss a stake made since
    const request = ++cooldownRequest.current;
    setCooldowns({});
    if (!isConnected) return;
    const entries = await Promise.all(tokens.map(async ({ address }) => {
      const remaining = await getUnstakeCooldown(address);
      return [address, remaining === null ? null : { remaining, readAt: performance.now() }] as const;
    }));
    if (cooldownRequest.current === request) setCooldowns(Object.fromEntries(entries));
  };

  // Refresh the displayed time; at zero, ask the blockchain again instead of unlocking by ourselves
  const [, setTick] = useState(0);
  useEffect(() => {
    const running = Object.values(cooldowns).filter((c): c is Cooldown => !!c && c.remaining > 0);
    if (running.length === 0) return;
    const timer = setInterval(() => {
      if (running.some((c) => remainingNow(c) === 0)) loadCooldowns();
      else setTick((tick) => tick + 1);
    }, 5000);
    return () => clearInterval(timer);
  }, [cooldowns]);

  // Also the "Réessayer" buttons shown after a failed read
  const refresh = () => {
    setDataLoaded(false);
    loadData();
    loadHistory();
    loadCooldowns();
  };

  useEffect(() => {
    currentAccount.current = isConnected ? account : null;
    // Never keep the previous account's balances on screen
    setTokenData({});
    setHistory(undefined);
    refresh();
  }, [isConnected, account]);

  const handleStake = async () => {
    if (!amount) return;
    const { success } = await stakeTokens(amount, selectedToken.address);
    if (success) {
      setAmount('');
      loadCooldowns();
      loadHistory();
      await loadData();
    }
  };

  const handleUnstake = async (token: Token) => {
    const { success } = await unstakeTokens(token.address);
    loadCooldowns();
    if (success) {
      loadHistory();
      await loadData();
    }
  };

  const selectedData: TokenData | undefined = tokenData[selectedToken.address];
  const stakedAssets = tokens.filter((token) => parseFloat(tokenData[token.address]?.staked ?? '0') > 0);
  const stakedReadFailed = tokens.some((token) => tokenData[token.address]?.staked === null);

  // Inline check of the typed amount; stakeTokens checks again with fresh values at click time
  const getAmountError = (): string | null => {
    if (!amount || selectedData?.decimals == null) return null;
    const validation = validateAmount(amount, selectedData.decimals);
    if (!validation.ok) return validation.error;
    if (selectedData.balance !== null && validation.value.gt(ethers.utils.parseUnits(selectedData.balance, selectedData.decimals))) {
      return `Solde insuffisant : ${selectedData.balance} ${selectedToken.symbol}`;
    }
    return null;
  };
  const amountError = getAmountError();

  const renderStatus = (cooldown: Cooldown | null | undefined) => {
    if (cooldown === undefined) return <span className="text-gray-400">…</span>;
    if (cooldown === null) {
      return (
        <span role="alert" className="text-xs text-red-600">
          Délai non vérifié : retrait bloqué.{" "}
          <button type="button" onClick={loadCooldowns} className="font-bold underline">
            Réessayer
          </button>
        </span>
      );
    }
    return cooldown.remaining === 0 ? (
      <span className="inline-flex items-center gap-1 bg-green-100 text-green-700 px-2 py-1 rounded text-xs font-bold">
        <Check className="w-3 h-3" /> Ready
      </span>
    ) : (
      <span className="inline-flex items-center gap-1 bg-orange-100 text-orange-700 px-2 py-1 rounded text-xs font-bold whitespace-nowrap">
        <History className="w-3 h-3" /> {formatRemaining(Math.max(1, remainingNow(cooldown)))} left
      </span>
    );
  };

  const formatAmount = (value: string | null | undefined) =>
    value == null ? '—' : parseFloat(value).toLocaleString('en-US', { maximumFractionDigits: 6 });
  // "—" when the amount or the price is unknown
  const formatUsd = (value: string | null | undefined, price: number | null | undefined) =>
    !value || price == null
      ? '—'
      : `$${(parseFloat(value) * price).toLocaleString('en-US', { minimumFractionDigits: 2, maximumFractionDigits: 2 })}`;

  // --- SKELETON LOADER COMPONENT ---
  const Skeleton = ({ className }: { className: string }) => (
    <div className={`animate-pulse bg-gray-200 rounded ${className}`}></div>
  );

  return (
    <div className="bg-gray-50 min-h-screen font-body text-dark flex flex-col">
      <Navbar />

      <main className="flex-grow pt-32 pb-20 px-4 sm:px-6">
        <div className="max-w-7xl mx-auto space-y-8">
          {/* Header de Page */}
          <div className="flex items-center gap-3 mb-8">
            <div className="p-3 bg-white rounded-lg shadow-sm border border-gray-100">
              <Coins className="w-6 h-6 text-gold" />
            </div>
            <div>
              <h1 className="text-3xl font-heading font-bold text-primary">
                Staking Dashboard
              </h1>
              <p className="text-gray-500">
                Manage your assets and earn rewards
              </p>
            </div>
          </div>

          {/* Wrong network: a state, not an event, so it stays until the network changes (same as /invest) */}
          {wrongNetwork && (
            <div role="status" className="bg-amber-50 border border-amber-200 rounded-xl p-4 flex flex-col sm:flex-row sm:items-center gap-3">
              <div className="flex items-start gap-3 flex-1">
                <AlertTriangle className="w-5 h-5 text-amber-600 mt-0.5 flex-shrink-0" />
                <p className="text-sm text-amber-800">
                  Réseau incorrect : le staking est disponible uniquement sur Sepolia.
                </p>
              </div>
              <button
                type="button"
                onClick={connect}
                disabled={connecting}
                className="bg-primary hover:bg-blue-900 text-white px-4 py-2 rounded-lg text-sm font-heading font-bold transition disabled:opacity-50"
              >
                Passer sur Sepolia
              </button>
            </div>
          )}

          {/* --- SECTION PRINCIPALE (Grid) --- */}
          <div className="grid grid-cols-1 lg:grid-cols-12 gap-8">
            {/* GAUCHE : FORMULAIRE (40%) */}
            <div className="lg:col-span-5 space-y-6">
              <div className="bg-white rounded-xl shadow-lg border border-gray-100 overflow-hidden relative">
                {/* Barre décorative or */}
                <div className="h-1 w-full bg-gradient-to-r from-primary to-gold"></div>

                <div className="p-6 md:p-8">
                  <h2 className="text-xl font-heading font-bold text-primary mb-6 flex items-center gap-2">
                    Stake Your Tokens
                  </h2>

                  {/* 1. SELECT TOKEN (CUSTOM DROPDOWN) */}
                  <div className="mb-6 relative">
                    <label className="block text-sm font-bold text-gray-700 mb-2">
                      Select Token
                    </label>

                    {isLoading ? (
                      <Skeleton className="h-16 w-full" />
                    ) : (
                      <>
                        <button
                          onClick={() => setIsDropdownOpen(!isDropdownOpen)}
                          className="w-full bg-gray-50 border border-gray-200 rounded-xl p-4 flex justify-between items-center hover:border-gold transition group text-left"
                        >
                          <div className="flex items-center gap-3">
                            <div
                              className={`w-8 h-8 rounded-full ${selectedToken.iconColor} flex items-center justify-center text-white font-bold text-xs`}
                            >
                              {selectedToken.symbol[0]}
                            </div>
                            <div>
                              <div className="font-bold text-primary">
                                {selectedToken.symbol}
                              </div>
                              <div className="text-xs text-gray-500">
                                Balance:{" "}
                                {formatAmount(selectedData?.balance)}{" "}
                                {selectedToken.symbol}
                              </div>
                            </div>
                          </div>
                          <ChevronDown
                            className={`w-5 h-5 text-gray-400 group-hover:text-gold transition ${
                              isDropdownOpen ? "rotate-180" : ""
                            }`}
                          />
                        </button>

                        {/* Dropdown Menu */}
                        {isDropdownOpen && (
                          <div className="absolute top-full left-0 w-full mt-2 bg-white border border-gray-100 rounded-xl shadow-xl z-20 overflow-hidden">
                            {tokens.map((token) => (
                              <div
                                key={token.symbol}
                                onClick={() => {
                                  setSelectedToken(token);
                                  setIsDropdownOpen(false);
                                }}
                                className="p-4 flex items-center gap-3 hover:bg-blue-50 cursor-pointer transition"
                              >
                                <div
                                  className={`w-6 h-6 rounded-full ${token.iconColor} flex items-center justify-center text-white text-[10px]`}
                                >
                                  {token.symbol[0]}
                                </div>
                                <span className="font-bold text-gray-700">
                                  {token.symbol}
                                </span>
                                <span className="ml-auto text-sm text-gray-400">
                                  {formatAmount(tokenData[token.address]?.balance)} available
                                </span>
                              </div>
                            ))}
                          </div>
                        )}
                      </>
                    )}
                  </div>

                  {/* 2. AMOUNT INPUT */}
                  <div className="mb-6">
                    <label className="block text-sm font-bold text-gray-700 mb-2">
                      Amount to Stake
                    </label>
                    <div className="relative">
                      <input
                        type="number"
                        value={amount}
                        onChange={(e) => setAmount(e.target.value)}
                        placeholder="0.00"
                        className="w-full pl-4 pr-20 py-4 rounded-xl border border-gray-200 bg-gray-50 text-xl font-mono font-bold text-primary focus:outline-none focus:border-gold focus:ring-1 focus:ring-gold transition"
                      />
                      <button
                        type="button"
                        onClick={() => setAmount(selectedData?.balance ?? '')}
                        disabled={loading || !selectedData?.balance}
                        className="disabled:opacity-50 disabled:pointer-events-none absolute right-2 top-1/2 -translate-y-1/2 bg-white border border-gray-200 text-xs font-bold text-primary px-3 py-1.5 rounded-lg hover:bg-gold hover:text-white hover:border-gold transition"
                      >
                        MAX
                      </button>
                    </div>
                    {amountError && (
                      <p role="alert" className="text-sm text-red-600 mt-2 break-words">{amountError}</p>
                    )}
                    <div className="text-right text-sm text-gray-400 mt-2 font-mono">
                      ≈ {formatUsd(amount, selectedData?.price)} USD
                    </div>
                  </div>

                  {/* 3. INFO BOX
                      Values requested by Hospice. None of them exists in TokenFarm.sol: the cooldown is
                      enforced by this page only, the minimum and the APY are just displayed.
                      See STAKING_PAGE_FIXES.md */}
                  <div className="bg-blue-50/50 rounded-lg p-4 border border-blue-100 mb-6">
                    <h3 className="text-primary font-bold text-sm mb-3 flex items-center gap-2">
                      <Info className="w-4 h-4 text-gold" /> Staking Info
                    </h3>
                    <ul className="text-sm text-gray-600 space-y-2">
                      <li className="flex justify-between">
                        <span>Minimum stake:</span>{" "}
                        <span className="font-mono font-bold">0.01 ETH</span>
                      </li>
                      <li className="flex justify-between">
                        <span>Cooldown period:</span>{" "}
                        <span className="font-mono font-bold">24 hours</span>
                      </li>
                      <li className="flex justify-between">
                        <span>Current APY:</span>{" "}
                        <span className="font-mono font-bold text-green-600">
                          12.5%
                        </span>
                      </li>
                    </ul>
                  </div>

                  {/* 4. CHECKBOX */}
                  <label className="flex items-start gap-3 mb-8 cursor-pointer group">
                    <div className="relative flex items-center">
                      <input
                        type="checkbox"
                        checked={isCooldownChecked}
                        onChange={(e) => setIsCooldownChecked(e.target.checked)}
                        className="peer h-5 w-5 cursor-pointer appearance-none rounded border border-gray-300 shadow-sm checked:border-gold checked:bg-gold hover:border-gold focus:outline-none transition"
                      />
                      <Check className="absolute left-1/2 top-1/2 -translate-x-1/2 -translate-y-1/2 w-3.5 h-3.5 text-white opacity-0 peer-checked:opacity-100 pointer-events-none" />
                    </div>
                    <span className="text-sm text-gray-500 group-hover:text-primary transition select-none">
                      I understand there is a{" "}
                      <span className="font-bold">24-hour cooldown period</span>{" "}
                      before unstaking.
                    </span>
                  </label>

                  {/* 5. MAIN BUTTON */}
                  {!isConnected ? (
                    // CAS 1 : Pas connecté -> Bouton Bleu pour connecter
                    <button
                      onClick={handleConnect}
                      disabled={walletPending}
                      className="w-full bg-primary hover:bg-blue-900 text-white font-heading font-bold py-4 rounded-xl shadow-lg transition flex items-center justify-center gap-2 disabled:opacity-60 disabled:cursor-not-allowed"
                    >
                      {walletPending
                        ? "En attente de MetaMask…"
                        : wrongNetwork
                        ? "Passer sur Sepolia"
                        : "Connect Wallet to Stake"}
                    </button>
                  ) : (
                    // CAS 2 : Connecté -> Bouton Or pour Staker
                    <button
                      onClick={handleStake}
                      disabled={
                        loading || !dataLoaded || !amount || !!amountError || !isCooldownChecked
                      }
                      className="w-full bg-gold hover:bg-gold-hover text-white font-heading font-bold py-4 rounded-xl shadow-lg hover:shadow-xl transition transform hover:-translate-y-0.5 disabled:opacity-50 disabled:cursor-not-allowed disabled:transform-none flex items-center justify-center gap-2"
                    >
                      {loading ? "Transaction en cours…" : `Stake ${amount} Tokens`}
                    </button>
                  )}

                  {/* Result of the last action, same look as on /invest */}
                  {actionMessage && (
                    <div
                      role={actionMessage.type === 'error' ? 'alert' : 'status'}
                      className={`border rounded-xl p-3 mt-4 flex items-start gap-2 ${MESSAGE_STYLES[actionMessage.type]}`}
                    >
                      <p className="text-sm flex-1 break-words">{actionMessage.text}</p>
                      <button type="button" onClick={clearActionMessage} aria-label="Fermer le message">
                        <X className="w-4 h-4" />
                      </button>
                    </div>
                  )}

                  {/* Petit texte de confirmation sous le bouton (Optionnel) */}
                  {isConnected && (
                    <p className="text-xs text-center mt-3 text-green-600 font-mono">
                      Wallet connected: {account?.substring(0, 6)}...
                      {account?.substring(account.length - 4)}
                    </p>
                  )}
                </div>
              </div>
            </div>

            {/* DROITE : STAKED ASSETS (60%) */}
            <div className="lg:col-span-7 space-y-6">
              <div className="bg-white rounded-xl shadow-lg border border-gray-100 p-6 md:p-8 min-h-[500px] flex flex-col">
                <h2 className="text-xl font-heading font-bold text-primary mb-6 flex items-center gap-2">
                  Your Staked Assets
                </h2>

                {isLoading ? (
                  <div className="space-y-4">
                    <Skeleton className="h-12 w-full" />
                    <Skeleton className="h-12 w-full" />
                    <Skeleton className="h-12 w-full" />
                  </div>
                ) : stakedAssets.length > 0 ? (
                  <div className="overflow-x-auto">
                    <table className="w-full text-left border-collapse">
                      <thead>
                        <tr className="text-gray-400 text-sm border-b border-gray-100">
                          <th className="pb-4 font-medium pl-2">Token</th>
                          <th className="pb-4 font-medium">Amount</th>
                          <th className="pb-4 font-medium">Value (USD)</th>
                          <th className="pb-4 font-medium">Status</th>
                          <th className="pb-4 font-medium text-right pr-2">
                            Action
                          </th>
                        </tr>
                      </thead>
                      <tbody className="divide-y divide-gray-50">
                        {stakedAssets.map((token) => (
                          <tr
                            key={token.address}
                            className="group hover:bg-gray-50 transition"
                          >
                            <td className="py-4 pl-2">
                              <div className="flex items-center gap-3">
                                <div className={`w-8 h-8 rounded-full ${token.iconColor} flex items-center justify-center font-bold text-xs text-white`}>
                                  {token.symbol[0]}
                                </div>
                                <span className="font-bold text-primary">
                                  {token.symbol}
                                </span>
                              </div>
                            </td>
                            <td className="py-4 font-mono">{formatAmount(tokenData[token.address].staked)}</td>
                            <td className="py-4 font-mono text-gray-500">
                              {formatUsd(tokenData[token.address].staked, tokenData[token.address].price)}
                            </td>
                            <td className="py-4">{renderStatus(cooldowns[token.address])}</td>
                            <td className="py-4 text-right pr-2">
                              {/* "All": the contract has no partial unstake */}
                              <button
                                type="button"
                                onClick={() => handleUnstake(token)}
                                disabled={loading || cooldowns[token.address]?.remaining !== 0}
                                className="whitespace-nowrap text-sm font-bold text-primary border border-gray-200 px-4 py-2 rounded-lg hover:bg-white hover:border-gold hover:text-gold transition disabled:opacity-40 disabled:cursor-not-allowed"
                              >
                                Unstake All
                              </button>
                            </td>
                          </tr>
                        ))}
                      </tbody>
                    </table>
                  </div>
                ) : !isConnected ? (
                  <p className="text-sm text-gray-500">
                    {wrongNetwork
                      ? "Passez sur Sepolia pour voir vos tokens stakés."
                      : "Connectez votre wallet pour voir vos tokens stakés."}
                  </p>
                ) : stakedReadFailed ? (
                  <p role="alert" className="text-sm text-red-600">
                    Lecture de vos tokens stakés impossible (voir la console).{" "}
                    <button type="button" onClick={refresh} className="font-bold underline">
                      Réessayer
                    </button>
                  </p>
                ) : (
                  // EMPTY STATE
                  <div className="flex-grow flex flex-col items-center justify-center text-center py-10">
                    <div className="w-16 h-16 bg-blue-50 rounded-full flex items-center justify-center mb-4">
                      <Wallet className="w-8 h-8 text-blue-300" />
                    </div>
                    <h3 className="text-lg font-bold text-primary mb-1">
                      You haven't staked any tokens yet
                    </h3>
                    <p className="text-gray-400 text-sm mb-6">
                      Start staking to earn rewards!
                    </p>
                  </div>
                )}
              </div>
            </div>
          </div>

          {/* --- SECTION BAS : HISTORY --- */}
          <div className="bg-white rounded-xl shadow-lg border border-gray-100 p-6 md:p-8">
            <h2 className="text-xl font-heading font-bold text-primary mb-2 flex items-center gap-2">
              Staking History
            </h2>
            {/* Always say which period was read: older operations are not shown */}
            <p className="text-sm text-gray-500 mb-6">
              {!isConnected
                ? "Connectez votre wallet sur Sepolia pour voir votre historique."
                : history === undefined
                ? "Lecture de l'historique…"
                : history === null
                ? "Lecture de l'historique impossible (voir la console)."
                : `${history.events.length === 0 ? "Aucune opération" : "Opérations"} depuis le ${history.since.toLocaleString("fr-FR", { dateStyle: "short", timeStyle: "short" })}. Les opérations plus anciennes ne sont pas affichées.`}
              {isConnected && history === null && (
                <button type="button" onClick={loadHistory} className="ml-1 font-bold underline">
                  Réessayer
                </button>
              )}
            </p>

            {isConnected && history === undefined && (
              <div className="space-y-4">
                <Skeleton className="h-6 w-full" />
                <Skeleton className="h-6 w-full" />
              </div>
            )}

            {isConnected && history && history.events.length > 0 && (
              <div className="overflow-x-auto">
                <table className="w-full text-left">
                  <thead>
                    <tr className="bg-gray-50 text-gray-500 text-sm uppercase tracking-wider">
                      <th className="p-4 rounded-l-lg">Action</th>
                      <th className="p-4">Token</th>
                      <th className="p-4">Amount</th>
                      <th className="p-4">Date</th>
                      <th className="p-4 rounded-r-lg text-right">Explore</th>
                    </tr>
                  </thead>
                  <tbody className="divide-y divide-gray-50">
                    {history.events.map((item) => (
                      <tr key={item.id} className="hover:bg-blue-50/30 transition">
                        <td className="p-4">
                          <span
                            className={`px-3 py-1 rounded-full text-xs font-bold ${
                              item.action === "Staked"
                                ? "bg-blue-100 text-blue-700"
                                : "bg-orange-100 text-orange-700"
                            }`}
                          >
                            {item.action}
                          </span>
                        </td>
                        <td className="p-4 font-bold text-primary">{selectedToken.symbol}</td>
                        <td className="p-4 font-mono text-gray-600">{formatAmount(item.amount)}</td>
                        <td className="p-4 text-gray-500 text-sm">
                          {item.date.toLocaleString("fr-FR", { dateStyle: "short", timeStyle: "short" })}
                        </td>
                        <td className="p-4 text-right">
                          <a
                            href={`https://sepolia.etherscan.io/tx/${item.hash}`}
                            target="_blank"
                            rel="noopener noreferrer"
                            aria-label="Voir la transaction sur Etherscan"
                            className="inline-flex items-center text-gold hover:text-gold-hover transition"
                          >
                            <ExternalLink className="w-4 h-4" />
                          </a>
                        </td>
                      </tr>
                    ))}
                  </tbody>
                </table>
              </div>
            )}
          </div>
        </div>
      </main>

      <Footer />
    </div>
  );
};

export default Staking;