import { BigNumber, ethers } from 'ethers';
import { useEffect, useState } from 'react';
import { PEFUND_ABI, PEFUND_ADDRESS, PEFUND_FIRST_DEPOSIT_BLOCK } from '../constants/pefund';
import { HISTORY_RPC_MAX_BLOCKS, HISTORY_RPC_URL } from '../constants/rpc';
import { loadHistoryCache, saveHistoryCache } from './pefundHistoryCache';
import { SEPOLIA_CHAIN_ID } from './useWalletAccount';

type Source = ethers.providers.JsonRpcProvider;

// Amounts are kept in base units (strings), and formatted with the on-chain decimals by the page
export type FundOperation = {
  id: string;
  kind: 'deposit' | 'withdraw';
  blockNumber: number;
  logIndex: number;
  hash: string;
  shares: string;
  eventAssets: string;          // amount of the event; for a withdrawal it still includes the exit fee
  assets: string | null;        // paid (deposit) or really received (withdrawal); null = not read
  otherParty: string | null;    // payer or receiver when it is not the user
  timestamp: number | null;     // null = not read
};

export type FundTokens = { asset: string; assetDecimals: number; shareDecimals: number; symbol: string };

// complete: read back to the fund's first deposit; limited: that block is unknown, recent blocks only;
// partial: an RPC refused the older blocks; stale: no new block could be read, only the operations
// saved by an earlier visit are shown; failed: nothing could be read
export type FundHistoryStatus = 'loading' | 'complete' | 'limited' | 'partial' | 'stale' | 'failed';

export type FundHistory = {
  account: string;
  status: FundHistoryStatus;
  operations: FundOperation[];  // newest first
  fromBlock: number | null;     // oldest block read; there is no gap between it and the latest block
  since: Date | null;           // date of fromBlock; null = not read
  tokens: FundTokens | null;
};

// Recent blocks go through MetaMask, with the same limits as the staking history
const WALLET_CHUNK_SIZE = 5000;
const RECENT_BLOCKS = 50000;
const PARALLEL_READS = 6;
// The page is updated every few chunks, not after each one: every update also reads a block date
const CHUNKS_PER_UPDATE = 10;
// The latest blocks can still be reorganised: they are never saved, so every visit reads them again
const REORG_MARGIN = 100;

// A read that never answers counts as failed (same rule as the staking page)
const READ_TIMEOUT_MS = 15000;
const withTimeout = <T>(read: Promise<T>): Promise<T> => {
  let timer: ReturnType<typeof setTimeout>;
  const timeout = new Promise<never>((_, reject) => {
    timer = setTimeout(() => reject(new Error('Read timed out')), READ_TIMEOUT_MS);
  });
  return Promise.race([read, timeout]).finally(() => clearTimeout(timer));
};

// First source that knows the answer; null when none does
const readFirst = async <T>(sources: Source[], read: (source: Source) => Promise<T | null>): Promise<T | null> => {
  for (const source of sources) {
    try {
      const value = await withTimeout(read(source));
      if (value !== null && value !== undefined) return value;
    } catch (error) {
      console.warn('Fund history read failed:', error);
    }
  }
  return null;
};

const fundInterface = new ethers.utils.Interface(PEFUND_ABI);
const DEPOSIT_TOPIC = fundInterface.getEventTopic('Deposit');
const WITHDRAW_TOPIC = fundInterface.getEventTopic('Withdraw');
const erc20Interface = new ethers.utils.Interface([
  'event Transfer(address indexed from, address indexed to, uint256 value)',
  'function decimals() view returns (uint8)',
  'function symbol() view returns (string)',
]);
const TRANSFER_TOPIC = erc20Interface.getEventTopic('Transfer');

const sameAddress = (a: string, b: string) => a.toLowerCase() === b.toLowerCase();

const readTokens = async (source: Source): Promise<FundTokens> => {
  const fund = new ethers.Contract(PEFUND_ADDRESS, PEFUND_ABI, source);
  const asset: string = await fund.asset();
  const token = new ethers.Contract(asset, erc20Interface, source);
  const [assetDecimals, shareDecimals, symbol] = await Promise.all([token.decimals(), fund.decimals(), token.symbol()]);
  return { asset, assetDecimals, shareDecimals, symbol };
};

// The user's deposits and withdrawals in one block range. The owner is filtered here rather than
// in the request: it is not in the same position in both events, which would double the requests.
const readOperations = async (source: Source, account: string, fromBlock: number, toBlock: number): Promise<FundOperation[]> => {
  const logs = await withTimeout(source.getLogs({
    address: PEFUND_ADDRESS,
    topics: [[DEPOSIT_TOPIC, WITHDRAW_TOPIC]],
    fromBlock,
    toBlock,
  }));
  return logs.flatMap((log): FundOperation[] => {
    const { name, args } = fundInterface.parseLog(log);
    if (!sameAddress(args.owner, account)) return [];
    const isDeposit = name === 'Deposit';
    return [{
      id: `${log.transactionHash}-${log.logIndex}`,
      kind: isDeposit ? 'deposit' : 'withdraw',
      blockNumber: log.blockNumber,
      logIndex: log.logIndex,
      hash: log.transactionHash,
      shares: args.shares.toString(),
      eventAssets: args.assets.toString(),
      assets: isDeposit ? args.assets.toString() : null,
      otherParty: isDeposit && !sameAddress(args.sender, account) ? args.sender : null,
      timestamp: null,
    }];
  });
};

// GoldenPEFund._withdraw emits Withdraw with the gross amount and the vault itself as receiver, then
// transfers the exit fee and finally the net amount. The net is therefore the last transfer out of
// the vault after the event. Nothing is computed from the current fees: if fee + net does not match
// the gross amount, the result is null and the page says that the amount is unavailable.
const readNetWithdrawal = (
  receipt: ethers.providers.TransactionReceipt,
  operation: FundOperation,
  asset: string,
): { amount: string; receiver: string } | null => {
  const nextOperation = Math.min(...receipt.logs
    .filter((log) => log.logIndex > operation.logIndex && sameAddress(log.address, PEFUND_ADDRESS)
      && (log.topics[0] === DEPOSIT_TOPIC || log.topics[0] === WITHDRAW_TOPIC))
    .map((log) => log.logIndex));
  const transfers = receipt.logs
    .filter((log) => log.logIndex > operation.logIndex && log.logIndex < nextOperation
      && sameAddress(log.address, asset) && log.topics[0] === TRANSFER_TOPIC)
    .sort((a, b) => a.logIndex - b.logIndex)
    .map((log) => erc20Interface.parseLog(log).args)
    .filter((args) => sameAddress(args.from, PEFUND_ADDRESS) && !sameAddress(args.to, PEFUND_ADDRESS));
  const total = transfers.reduce((sum, args) => sum.add(args.value), BigNumber.from(0));
  if (transfers.length === 0 || transfers.length > 2 || !total.eq(operation.eventAssets)) return null;
  const net = transfers[transfers.length - 1];
  return { amount: net.value.toString(), receiver: net.to };
};

// Fills in what the event does not contain: the date and, for a withdrawal, the net amount
const completeOperation = async (operation: FundOperation, account: string, asset: string, sources: Source[]): Promise<FundOperation> => {
  const completed = { ...operation };
  const [timestamp, net] = await Promise.all([
    operation.timestamp ?? readFirst(sources, async (source) => (await source.getBlock(operation.blockNumber))?.timestamp ?? null),
    operation.assets !== null ? null : readFirst(sources, async (source) => {
      const receipt = await source.getTransactionReceipt(operation.hash);
      return receipt && readNetWithdrawal(receipt, operation, asset);
    }),
  ]);
  completed.timestamp = timestamp;
  if (net) {
    completed.assets = net.amount;
    completed.otherParty = sameAddress(net.receiver, account) ? null : net.receiver;
  }
  return completed;
};

// Reads from the latest block back to the fund's first deposit, and reports progress along the way
const readHistory = async (account: string, isCancelled: () => boolean, onUpdate: (history: FundHistory) => void) => {
  const archive = new ethers.providers.StaticJsonRpcProvider(HISTORY_RPC_URL, parseInt(SEPOLIA_CHAIN_ID, 16));
  const wallet = window.ethereum ? new ethers.providers.Web3Provider(window.ethereum) : archive;

  const cached = loadHistoryCache(account);
  const reportNothingRead = (tokens: FundTokens | null) => onUpdate({
    account,
    status: cached ? 'stale' : 'failed',
    operations: cached?.operations ?? [],
    fromBlock: cached?.fromBlock ?? null,
    since: null,
    tokens,
  });

  const [latestBlock, tokens] = await Promise.all([
    readFirst([wallet, archive], (source) => source.getBlockNumber()),
    cached?.tokens ?? readFirst([wallet, archive], readTokens),
  ]);
  if (isCancelled()) return;
  if (latestBlock === null || tokens === null) {
    reportNothingRead(tokens);
    return;
  }

  const recentFloor = Math.max(0, latestBlock - RECENT_BLOCKS + 1);
  const startBlock = PEFUND_FIRST_DEPOSIT_BLOCK ?? recentFloor;
  let operations: FundOperation[] = [];
  let oldestRead = latestBlock + 1;
  let cacheMerged = false;
  let chunksSinceUpdate = 0;
  const attempted = new Set<string>();

  const update = async (status: FundHistoryStatus) => {
    chunksSinceUpdate = 0;
    // Old blocks: the archive RPC first, MetaMask's RPC has usually dropped their receipts.
    // Each operation is tried once per reading, a few at a time.
    const missing = operations.filter((op) => (op.timestamp === null || op.assets === null) && !attempted.has(op.id));
    for (let i = 0; i < missing.length; i += PARALLEL_READS) {
      const completed = await Promise.all(missing.slice(i, i + PARALLEL_READS).map((op) => {
        attempted.add(op.id);
        return completeOperation(op, account, tokens.asset, op.blockNumber >= recentFloor ? [wallet, archive] : [archive, wallet]);
      }));
      if (isCancelled()) return;
      operations = operations.map((op) => completed.find(({ id }) => id === op.id) ?? op);
    }
    // Caches saved by an earlier version go back to the deployment: the period still starts at the first deposit
    const fromBlock = Math.max(oldestRead, PEFUND_FIRST_DEPOSIT_BLOCK ?? 0);
    // A reading that has not reached the saved period yet must not replace it
    const toBlock = Math.max(latestBlock - REORG_MARGIN, cached?.toBlock ?? 0);
    if ((!cached || cacheMerged) && fromBlock <= toBlock) {
      saveHistoryCache(account, { fromBlock, toBlock, tokens, operations: operations.filter((op) => op.blockNumber <= toBlock) });
    }
    const timestamp = await readFirst([wallet, archive], async (source) => (await source.getBlock(fromBlock))?.timestamp ?? null);
    if (isCancelled()) return;
    operations.sort((a, b) => b.blockNumber - a.blockNumber || b.logIndex - a.logIndex);
    onUpdate({
      account,
      status,
      operations,
      fromBlock,
      since: timestamp === null ? null : new Date(timestamp * 1000),
      tokens,
    });
  };

  // Walks back to `floor`. Chunks are requested in parallel but used in order, and the walk stops at
  // the first one that fails: the period shown never has a gap.
  const walkBack = async (source: Source, floor: number, chunkSize: number, parallel: number, attempts: number) => {
    const readChunk = async (fromBlock: number, toBlock: number): Promise<FundOperation[] | null> => {
      for (let attempt = 1; attempt <= attempts && !isCancelled(); attempt++) {
        try {
          return await readOperations(source, account, fromBlock, toBlock);
        } catch (error) {
          console.warn(`Fund history: blocks ${fromBlock}-${toBlock} not read (attempt ${attempt})`, error);
        }
      }
      return null;
    };
    let next = oldestRead - 1;
    const pending: { fromBlock: number; result: Promise<FundOperation[] | null> }[] = [];
    const fill = () => {
      while (pending.length < parallel && next >= floor) {
        const fromBlock = Math.max(floor, next - chunkSize + 1);
        pending.push({ fromBlock, result: readChunk(fromBlock, next) });
        next = fromBlock - 1;
      }
    };
    for (fill(); pending.length > 0; fill()) {
      const { fromBlock, result } = pending.shift()!;
      const found = await result;
      if (found === null || isCancelled()) return;
      operations.push(...found);
      oldestRead = fromBlock;
      if (++chunksSinceUpdate >= CHUNKS_PER_UPDATE) await update('loading');
    }
  };

  const readDownTo = async (floor: number) => {
    // MetaMask first for the recent blocks, one request at a time; whatever it refuses is left to the archive RPC
    if (oldestRead > Math.max(floor, recentFloor)) {
      await walkBack(wallet, Math.max(floor, recentFloor), WALLET_CHUNK_SIZE, 1, 1);
      if (!isCancelled() && oldestRead <= latestBlock) await update('loading');
    }
    if (!isCancelled() && oldestRead > floor) {
      await walkBack(archive, floor, HISTORY_RPC_MAX_BLOCKS, PARALLEL_READS, 2);
    }
  };

  // New blocks first, then the saved period, then whatever an interrupted reading left before it
  if (cached) {
    await readDownTo(cached.toBlock + 1);
    if (isCancelled()) return;
    if (oldestRead <= cached.toBlock + 1) {
      operations.push(...cached.operations.filter((op) => op.blockNumber < oldestRead));
      oldestRead = Math.min(oldestRead, cached.fromBlock);
      cacheMerged = true;
    }
  }
  if (!cached || cacheMerged) await readDownTo(startBlock);
  if (isCancelled()) return;
  if (oldestRead > latestBlock) {
    reportNothingRead(tokens);
  } else if (oldestRead > startBlock) {
    await update('partial');
  } else {
    await update(PEFUND_FIRST_DEPOSIT_BLOCK === null ? 'limited' : 'complete');
  }
};

// null while there is no wallet on Sepolia
export const usePEFundHistory = (account: string | null, isSepolia: boolean) => {
  const [history, setHistory] = useState<FundHistory | null>(null);
  const [version, setVersion] = useState(0);

  useEffect(() => {
    if (!account || !isSepolia) {
      setHistory(null);
      return;
    }
    let cancelled = false;
    // A reload keeps the operations on screen; another account starts from an empty list
    setHistory((previous) => previous?.account === account
      ? { ...previous, status: 'loading' }
      : { account, status: 'loading', operations: [], fromBlock: null, since: null, tokens: null });
    const onUpdate = (next: FundHistory) => {
      if (!cancelled) setHistory(next);
    };
    readHistory(account, () => cancelled, onUpdate).catch((error) => {
      console.error('Error reading the fund history:', error);
      onUpdate({ account, status: 'failed', operations: [], fromBlock: null, since: null, tokens: null });
    });
    return () => {
      cancelled = true;
    };
  }, [account, isSepolia, version]);

  return {
    // Never show the previous account's operations, not even for one render
    history: history?.account === account ? history : null,
    reloadHistory: () => setVersion((current) => current + 1),
  };
};
