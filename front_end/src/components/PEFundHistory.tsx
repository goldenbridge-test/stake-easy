import { ethers } from 'ethers';
import { ExternalLink } from 'lucide-react';
import type { FundHistory } from '../hooks/usePEFundHistory';

const formatUnits = (raw: string, decimals: number) =>
  parseFloat(ethers.utils.formatUnits(raw, decimals)).toLocaleString('fr-FR', { minimumFractionDigits: 2, maximumFractionDigits: 6 });

const formatDate = (date: Date) => date.toLocaleString('fr-FR', { dateStyle: 'short', timeStyle: 'short' });

const shortAddress = (address: string) => `${address.slice(0, 6)}...${address.slice(-4)}`;

// Always says which period was read, so a partial history is never taken for a complete one
const describePeriod = ({ status, operations, fromBlock, since }: FundHistory): string => {
  if (status === 'failed') return "Lecture de l'historique impossible (voir la console).";
  if (status === 'stale') return "L'historique n'a pas pu être actualisé : des opérations récentes peuvent manquer.";
  if (fromBlock === null) return "Lecture de l'historique…";

  const start = since ? `le ${formatDate(since)}` : `le bloc ${fromBlock.toLocaleString('fr-FR')}`;
  const found = operations.length === 0 ? 'Aucune opération' : 'Opérations';
  if (status === 'complete') return `${found} depuis le premier dépôt dans le fonds, ${start}.`;
  if (status === 'loading') return `${found} depuis ${start}. Lecture en cours…`;
  if (status === 'partial') return `${found} depuis ${start}. Les opérations plus anciennes n'ont pas pu être lues.`;
  return `${found} depuis ${start}. Les opérations plus anciennes ne sont pas affichées.`;
};

type Props = {
  history: FundHistory | null;  // null = no wallet on Sepolia
  wrongNetwork: boolean;        // wallet connected, but on another network
  onRetry: () => void;
};

const PEFundHistory = ({ history, wrongNetwork, onRetry }: Props) => {
  const tokens = history?.tokens;
  const canRetry = history?.status === 'failed' || history?.status === 'stale' || history?.status === 'partial';

  return (
    <section className="bg-white border border-gray-200 rounded-2xl p-6 mt-8 shadow-sm">
      <h3 className="font-heading font-bold text-primary mb-2">Historique de mes opérations</h3>
      <p role="status" className="text-sm text-gray-500">
        {history
          ? describePeriod(history)
          : wrongNetwork
            ? 'Passez sur Sepolia pour voir votre historique.'
            : 'Connectez votre wallet sur Sepolia pour voir votre historique.'}
        {canRetry && (
          <button type="button" onClick={onRetry} className="ml-1 font-bold underline">
            Réessayer
          </button>
        )}
      </p>

      {history && tokens && history.operations.length > 0 && (
        // relative: keeps the hidden column title inside the scrolling area on small screens
        <div className="relative overflow-x-auto mt-4">
          <table className="w-full text-left text-sm">
            <thead>
              <tr className="text-gray-400 border-b border-gray-100">
                <th className="py-2 pr-4 font-normal">Opération</th>
                <th className="py-2 pr-4 font-normal">Montant ({tokens.symbol})</th>
                <th className="py-2 pr-4 font-normal">Parts (GPEF)</th>
                <th className="py-2 pr-4 font-normal">Date</th>
                <th className="py-2 font-normal"><span className="sr-only">Transaction</span></th>
              </tr>
            </thead>
            <tbody className="divide-y divide-gray-100">
              {history.operations.map((operation) => {
                const isDeposit = operation.kind === 'deposit';
                return (
                  <tr key={operation.id}>
                    <td className="py-3 pr-4">
                      <span className={`px-3 py-1 rounded-full text-xs font-bold ${isDeposit ? 'bg-blue-100 text-blue-700' : 'bg-orange-100 text-orange-700'}`}>
                        {isDeposit ? 'Dépôt' : 'Retrait'}
                      </span>
                    </td>
                    <td className="py-3 pr-4 text-dark">
                      {/* Never fall back to the event amount of a withdrawal: it includes the exit fee */}
                      {operation.assets === null
                        ? <span className="text-gray-400">montant non disponible</span>
                        : <>{formatUnits(operation.assets, tokens.assetDecimals)} <span className="text-gray-400">{isDeposit ? 'versés' : 'reçus'}</span></>}
                      {operation.otherParty && (
                        <span title={operation.otherParty} className="block text-xs text-gray-400">
                          par {shortAddress(operation.otherParty)}
                        </span>
                      )}
                    </td>
                    <td className="py-3 pr-4 text-dark whitespace-nowrap">
                      {isDeposit ? '+' : '−'}{formatUnits(operation.shares, tokens.shareDecimals)}
                    </td>
                    <td className="py-3 pr-4 text-gray-500 whitespace-nowrap">
                      {operation.timestamp === null ? '—' : formatDate(new Date(operation.timestamp * 1000))}
                    </td>
                    <td className="py-3">
                      <a
                        href={`https://sepolia.etherscan.io/tx/${operation.hash}`}
                        target="_blank"
                        rel="noopener noreferrer"
                        aria-label="Voir la transaction sur Etherscan"
                        className="text-primary hover:opacity-70"
                      >
                        <ExternalLink className="w-4 h-4" />
                      </a>
                    </td>
                  </tr>
                );
              })}
            </tbody>
          </table>
        </div>
      )}
    </section>
  );
};

export default PEFundHistory;
