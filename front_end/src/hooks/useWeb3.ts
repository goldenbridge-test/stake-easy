import { useRef, useState } from 'react';
import { BigNumber, ethers } from 'ethers';
import { GOLDEN_TOKEN_ADDRESS, TOKEN_FARM_ABI, TOKEN_FARM_ADDRESS } from '../constants/staking';
import { ActionMessage, validateAmount } from './usePEFund';
import { SEPOLIA_CHAIN_ID } from './useWalletAccount';

const ERC20_ABI = [
  "function approve(address spender, uint256 amount) public returns (bool)",
  "function allowance(address owner, address spender) public view returns (uint256)",
  "function balanceOf(address account) public view returns (uint256)",
  "function decimals() public view returns (uint8)",
  "function symbol() public view returns (string)"
];

export type StakingTxResult = { success: boolean; txHash?: string };

export type StakingEvent = {
  id: string;
  action: 'Staked' | 'Unstaked';
  amount: string;
  date: Date;
  hash: string;
};

// since = date of the oldest block really read, so the page can say which period it shows
export type StakingHistory = { events: StakingEvent[]; since: Date };

// RPC providers limit how many blocks one log request may cover, and some drop old logs.
// 10 requests of 5,000 blocks: about 7 days on Sepolia (12 s per block) when all of them answer.
const LOG_CHUNK_SIZE = 5000;
const LOG_CHUNK_COUNT = 10;

// A read that never answers counts as failed, so the page cannot stay on its loading blocks forever
const READ_TIMEOUT_MS = 15000;
const withTimeout = <T>(read: Promise<T>): Promise<T> => {
  let timer: ReturnType<typeof setTimeout>;
  const timeout = new Promise<never>((_, reject) => {
    timer = setTimeout(() => reject(new Error('Read timed out')), READ_TIMEOUT_MS);
  });
  return Promise.race([read, timeout]).finally(() => clearTimeout(timer));
};

export const useWeb3 = () => {
  const [account, setAccount] = useState<string | null>(null);
  const [provider, setProvider] = useState<ethers.providers.Web3Provider | null>(null);
  const [loading, setLoading] = useState(false);
  // Result of the last action, shown in the page instead of an alert popup
  const [actionMessage, setActionMessage] = useState<ActionMessage | null>(null);
  // Blocks a second click before React has re-rendered the disabled button
  const txPending = useRef(false);

  const showMessage = (type: ActionMessage['type'], text: string) => setActionMessage({ type, text });
  const clearActionMessage = () => setActionMessage(null);

  // --- 1. CONNEXION METAMASK ---
  const connectWallet = async () => {
    if (window.ethereum) {
      try {
        const provider = new ethers.providers.Web3Provider(window.ethereum);
        await provider.send("eth_requestAccounts", []); // Ouvre Metamask
        const signer = provider.getSigner();
        const address = await signer.getAddress();
        setProvider(provider);
        setAccount(address);
        return true;
      } catch (error) {
        console.error("Erreur connexion:", error);
        return false;
      }
    } else {
      alert("Installez Metamask !");
      return false;
    }
  };

  // --- 2. TRANSACTIONS (STAKE / UNSTAKE) ---

  // Click-time network check: asks MetaMask directly, before any read or popup
  const checkNetwork = async (): Promise<boolean> => {
    if (!provider) return false;
    const chainId: string = await provider.send('eth_chainId', []);
    if (chainId.toLowerCase() === SEPOLIA_CHAIN_ID) return true;
    showMessage('error', 'Réseau incorrect : passez sur Sepolia.');
    return false;
  };

  // Runs one action at a time and turns failures into a French message in the page
  const runTransaction = async (
    action: (signer: ethers.Signer, user: string) => Promise<StakingTxResult>,
    refusedText: string,
    failedText: string
  ): Promise<StakingTxResult> => {
    if (!provider || !account || txPending.current) return { success: false };
    txPending.current = true;
    setLoading(true);
    clearActionMessage();
    try {
      if (!(await checkNetwork())) return { success: false };
      // Signer tied to the displayed account: the balances checked are those of the sender
      return await action(provider.getSigner(account), account);
    } catch (error: any) {
      console.error('Error during staking transaction:', error);
      // ethers 5 maps a MetaMask rejection to ACTION_REJECTED; other wallets surface the raw code 4001
      if (error?.code === 'ACTION_REJECTED' || error?.code === 4001) showMessage('info', refusedText);
      else showMessage('error', failedText);
      return { success: false };
    } finally {
      txPending.current = false;
      setLoading(false);
    }
  };

  // Approve (only if needed) then stake. Everything that would make the contract revert
  // is checked first, so the user does not pay gas for nothing.
  const stakeTokens = (amount: string, tokenAddress: string = GOLDEN_TOKEN_ADDRESS) =>
    runTransaction(async (signer, user) => {
      const tokenContract = new ethers.Contract(tokenAddress, ERC20_ABI, signer);
      const farmContract = new ethers.Contract(TOKEN_FARM_ADDRESS, TOKEN_FARM_ABI, signer);

      // These reads also throw if one of the addresses holds no contract
      const [isAllowed, decimals, symbol, balance, staked, maxStake, allowance]: [
        boolean, number, string, BigNumber, BigNumber, BigNumber, BigNumber
      ] = await Promise.all([
        farmContract.tokenIsAllowed(tokenAddress),
        tokenContract.decimals(),
        tokenContract.symbol(),
        tokenContract.balanceOf(user),
        farmContract.stakingBalance(tokenAddress, user),
        farmContract.maxStakePerUser(),
        tokenContract.allowance(user, TOKEN_FARM_ADDRESS),
      ]);

      const fail = (text: string): StakingTxResult => {
        showMessage('error', text);
        return { success: false };
      };
      const format = (value: BigNumber) => `${ethers.utils.formatUnits(value, decimals)} ${symbol}`;

      if (!isAllowed) return fail("Ce token n'est pas accepté par le contrat de staking.");
      const validation = validateAmount(amount, decimals);
      if (!validation.ok) return fail(validation.error);
      const value = validation.value;
      if (value.gt(balance)) return fail(`Solde insuffisant : ${format(balance)}`);
      if (staked.add(value).gt(maxStake)) {
        return fail(`Limite dépassée : ${format(maxStake)} stakés au maximum par utilisateur (déjà stakés : ${format(staked)}).`);
      }

      // Approve exactly the amount, and only if the current allowance does not cover it
      if (allowance.lt(value)) {
        const txApprove = await tokenContract.approve(TOKEN_FARM_ADDRESS, value);
        await txApprove.wait();
      }
      const txStake = await farmContract.stakeTokens(value, tokenAddress);
      await txStake.wait();

      showMessage('success', `Staking réussi : ${format(value)}.`);
      return { success: true, txHash: txStake.hash };
    }, "Transaction refusée dans MetaMask : aucun token n'a été staké.", 'Échec du staking (voir la console).');

  // The contract has no partial unstake: it always returns the whole staked amount
  const unstakeTokens = (tokenAddress: string = GOLDEN_TOKEN_ADDRESS) =>
    runTransaction(async (signer, user) => {
      const farmContract = new ethers.Contract(TOKEN_FARM_ADDRESS, TOKEN_FARM_ABI, signer);
      const staked: BigNumber = await farmContract.stakingBalance(tokenAddress, user);
      if (staked.isZero()) {
        showMessage('error', "Vous n'avez aucun token à retirer.");
        return { success: false };
      }
      const tx = await farmContract.unstakeTokens(tokenAddress);
      await tx.wait();
      showMessage('success', 'Retrait réussi : tous vos tokens stakés sont revenus dans votre wallet.');
      return { success: true, txHash: tx.hash };
    }, "Transaction refusée dans MetaMask : aucun token n'a été retiré.", 'Échec du retrait (voir la console).');

  // --- 3. LECTURES (gratuites) ---
  // Reads return null when the value is unknown, so the page never shows a fake zero

  const readContracts = (tokenAddress: string) => {
    if (!provider || !account) throw new Error('Wallet not connected');
    return {
      user: account,
      token: new ethers.Contract(tokenAddress, ERC20_ABI, provider),
      farm: new ethers.Contract(TOKEN_FARM_ADDRESS, TOKEN_FARM_ABI, provider),
    };
  };

  const getTokenDecimals = async (tokenAddress: string): Promise<number | null> => {
    try {
      return await withTimeout(readContracts(tokenAddress).token.decimals());
    } catch (error) {
      console.error('Error getTokenDecimals:', error);
      return null;
    }
  };

  const getTokenBalance = async (tokenAddress: string): Promise<string | null> => {
    try {
      const { user, token } = readContracts(tokenAddress);
      const [balance, decimals] = await withTimeout(Promise.all([token.balanceOf(user), token.decimals()]));
      return ethers.utils.formatUnits(balance, decimals);
    } catch (error) {
      console.error('Error getTokenBalance:', error);
      return null;
    }
  };

  const getStakingBalance = async (tokenAddress: string): Promise<string | null> => {
    try {
      const { user, token, farm } = readContracts(tokenAddress);
      const [staked, decimals] = await withTimeout(Promise.all([farm.stakingBalance(tokenAddress, user), token.decimals()]));
      return ethers.utils.formatUnits(staked, decimals);
    } catch (error) {
      console.error('Error getStakingBalance:', error);
      return null;
    }
  };

  // Price in USD: despite its name, getTokenEthPrice reads the token's USD price feed.
  // It reverts when the feed is missing or outdated, hence null.
  const getTokenPrice = async (tokenAddress: string): Promise<number | null> => {
    try {
      const [price, decimals]: [BigNumber, number] = await withTimeout<[BigNumber, number]>(readContracts(tokenAddress).farm.getTokenEthPrice(tokenAddress));
      return parseFloat(ethers.utils.formatUnits(price, decimals));
    } catch (error) {
      console.error('Error getTokenPrice:', error);
      return null;
    }
  };

  // The user's recent TokenStaked/TokenUnstaked events, newest first; null if nothing could be read
  const getStakingEvents = async (tokenAddress: string): Promise<StakingHistory | null> => {
    try {
      if (!provider) return null;
      const { user, token, farm } = readContracts(tokenAddress);
      const [decimals, latestBlock]: [number, number] = await withTimeout(Promise.all([token.decimals(), provider.getBlockNumber()]));
      const topics = [
        [farm.interface.getEventTopic('TokenStaked'), farm.interface.getEventTopic('TokenUnstaked')],
        ethers.utils.hexZeroPad(user, 32),
        ethers.utils.hexZeroPad(tokenAddress, 32),
      ];

      // Walk back from the latest block and stop at the first refusal: the period stays without gaps
      const logs: ethers.providers.Log[] = [];
      let oldestRead: number | null = null;
      let toBlock = latestBlock;
      for (let i = 0; i < LOG_CHUNK_COUNT && toBlock >= 0; i++) {
        const fromBlock = Math.max(0, toBlock - LOG_CHUNK_SIZE + 1);
        try {
          logs.push(...await withTimeout(provider.getLogs({ address: TOKEN_FARM_ADDRESS, topics, fromBlock, toBlock })));
        } catch (error) {
          console.warn('Staking history stops at block', toBlock, error);
          break;
        }
        oldestRead = fromBlock;
        toBlock = fromBlock - 1;
      }
      if (oldestRead === null) return null;

      const blockDate = async (block: number) => new Date((await withTimeout(provider.getBlock(block))).timestamp * 1000);
      logs.sort((a, b) => b.blockNumber - a.blockNumber || b.logIndex - a.logIndex);
      const events = await Promise.all(logs.map(async (log): Promise<StakingEvent> => {
        const { name, args } = farm.interface.parseLog(log);
        return {
          id: `${log.transactionHash}-${log.logIndex}`,
          action: name === 'TokenStaked' ? 'Staked' : 'Unstaked',
          amount: ethers.utils.formatUnits(args.amount, decimals),
          date: await blockDate(log.blockNumber),
          hash: log.transactionHash,
        };
      }));
      return { events, since: await blockDate(oldestRead) };
    } catch (error) {
      console.error('Error getStakingEvents:', error);
      return null;
    }
  };

const addAllowedToken = async (tokenAddress: string, priceFeedAddress: string) => {
  if (!provider || !account) return;
  
  try {
    const signer = provider.getSigner();
    const farmContract = new ethers.Contract(TOKEN_FARM_ADDRESS, TOKEN_FARM_ABI, signer);
    
    // Appeler la fonction du contrat
    const tx = await farmContract.addAllowedTokens(tokenAddress, priceFeedAddress);
    
    // Attendre confirmation
    await tx.wait();
    
    alert("Token ajouté avec succès !");
    
  } catch (error) {
    console.error("Erreur add token:", error);
    alert("Erreur lors de l'ajout du token");
  }
};
const distributeRewardsToAll = async () => {
  if (!provider || !account) return;
  
  try {
    const signer = provider.getSigner();
    const farmContract = new ethers.Contract(TOKEN_FARM_ADDRESS, TOKEN_FARM_ABI, signer);
    
    // Appeler la fonction
    const tx = await farmContract.issueTokens();
    await tx.wait();
    
    alert("Rewards distribués à tous les stakers !");
    
  } catch (error) {
    console.error("Erreur distribution:", error);
  }
};

const isAdmin = async () => {
  if (!provider || !account) return false;
  
  try {
    const signer = provider.getSigner();
    const farmContract = new ethers.Contract(TOKEN_FARM_ADDRESS, TOKEN_FARM_ABI, signer);
    
    // Supposons que ton contrat a une fonction owner() ou isAdmin()
    const owner = await farmContract.owner();
    
    return owner.toLowerCase() === account.toLowerCase();
    
  } catch (error) {
    return false;
  }
};



  return {
    account,
    isConnected: !!account,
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
    addAllowedToken,
    distributeRewardsToAll,
    isAdmin,
  };
};