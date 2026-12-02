import { useEffect, useRef, useState } from "react";
import { AlertTriangle, Loader2 } from "lucide-react";
import { balanceWarning, fmtAmount } from "./strategyLogic";
import type { ConnectionTest, Strategy } from "./strategyTypes";

interface Props {
  strategy: Strategy;
  busy: boolean;
  /** Erreur renvoyée par le serveur au dernier essai (clés refusées, exchange injoignable, …). */
  error: string | null;
  onTestConnection: () => Promise<ConnectionTest>;
  onConfirm: () => void;
  onCancel: () => void;
}

/** Démarrage d'une stratégie LIVE (argent réel) : test de la connexion, case à cocher ET saisie du symbole. */
const LiveStartModal = ({ strategy, busy, error, onTestConnection, onConfirm, onCancel }: Props) => {
  const [acked, setAcked] = useState(false);
  const [typed, setTyped] = useState("");
  const [test, setTest] = useState<{ loading: boolean; result?: ConnectionTest; error?: string }>({ loading: false });
  const ref = useRef<HTMLDivElement>(null);

  useEffect(() => {
    ref.current?.focus();
  }, []);
  useEffect(() => {
    const onKey = (e: KeyboardEvent) => {
      if (e.key === "Escape" && !busy) onCancel();
    };
    window.addEventListener("keydown", onKey);
    return () => window.removeEventListener("keydown", onKey);
  }, [busy, onCancel]);

  const runTest = async () => {
    setTest({ loading: true });
    try {
      setTest({ loading: false, result: await onTestConnection() });
    } catch (e) {
      setTest({ loading: false, error: e instanceof Error ? e.message : "Test impossible." });
    }
  };

  const warning = test.result ? balanceWarning(test.result.balances, strategy.symbol, strategy.balance_quote) : null;
  const ready = acked && typed.trim() === strategy.symbol && !busy;

  return (
    <div className="fixed inset-0 z-50 flex items-center justify-center bg-black/50 p-4 overflow-y-auto">
      <div ref={ref} tabIndex={-1} role="dialog" aria-modal="true" aria-labelledby="live-title" className="bg-white rounded-xl shadow-2xl max-w-lg w-full p-6 outline-none border-t-4 border-red-500">
        <h2 id="live-title" className="text-lg font-heading font-bold text-red-700 flex items-center gap-2 mb-3">
          <AlertTriangle className="w-5 h-5" /> Démarrer en LIVE (argent réel)
        </h2>
        <dl className="text-sm grid grid-cols-2 gap-y-1 bg-gray-50 rounded-lg p-3 mb-3">
          <dt className="text-gray-500">Actif</dt><dd className="font-mono font-bold">{strategy.symbol} ({strategy.exchange})</dd>
          <dt className="text-gray-500">Capital configuré</dt><dd className="font-mono">{fmtAmount(strategy.balance_quote)}</dd>
          <dt className="text-gray-500">Discount</dt><dd className="font-mono">{fmtAmount(strategy.discount_pct)} %</dd>
          <dt className="text-gray-500">Connexion</dt><dd>{strategy.connection_label ?? "—"}</dd>
        </dl>

        <div className="text-sm space-y-3">
          <p>
            Des ordres <strong>réels</strong> seront passés sur ton compte, automatiquement, à chaque scan (toutes les 4 h). Arrêter la stratégie plus tard
            <strong> ne ferme aucune position</strong> déjà ouverte : elle reste détenue sur l'exchange.
          </p>

          <div>
            <button type="button" onClick={runTest} disabled={test.loading || busy} className="px-3 py-1.5 rounded-lg border border-gray-300 text-sm font-bold hover:bg-gray-50 disabled:opacity-50">
              {test.loading ? <span className="inline-flex items-center gap-2"><Loader2 className="w-4 h-4 animate-spin" /> Test…</span> : "Tester la connexion et voir mes soldes"}
            </button>
            {test.error && <p role="alert" className="text-red-600 mt-2">{test.error}</p>}
            {test.result && (
              <p role="status" className="text-green-700 mt-2">
                Connexion valide. Soldes : {Object.entries(test.result.balances).map(([c, a]) => `${c} ${a}`).join(" · ") || "aucun solde positif"}.
              </p>
            )}
            {warning && <p role="alert" className="text-orange-700 bg-orange-50 border border-orange-200 rounded-lg p-2 mt-2">{warning}</p>}
          </div>

          <label className="flex items-start gap-2 text-red-700 bg-red-50 border border-red-200 rounded-lg p-3">
            <input type="checkbox" checked={acked} onChange={(e) => setAcked(e.target.checked)} className="mt-0.5" />
            <span>Je comprends que cette stratégie passera des ordres réels avec mon argent.</span>
          </label>

          <div>
            <label htmlFor="live-confirm" className="block font-bold mb-1">Tape <span className="font-mono">{strategy.symbol}</span> pour confirmer</label>
            <input id="live-confirm" value={typed} onChange={(e) => setTyped(e.target.value)} autoComplete="off" spellCheck={false}
              className="w-full px-3 py-2 rounded-lg border border-gray-300 font-mono text-sm outline-none focus:border-red-400" />
          </div>

          {error && <p role="alert" className="text-red-600">{error}</p>}
        </div>

        <div className="mt-6 flex justify-end gap-3">
          <button type="button" onClick={onCancel} disabled={busy} className="px-4 py-2 rounded-lg border border-gray-300 text-gray-700 hover:bg-gray-50 text-sm font-bold disabled:opacity-50">Annuler</button>
          <button type="button" onClick={onConfirm} disabled={!ready} className="px-4 py-2 rounded-lg bg-red-600 hover:bg-red-700 text-white text-sm font-bold disabled:opacity-50">
            {busy ? "Démarrage…" : "Démarrer en LIVE"}
          </button>
        </div>
      </div>
    </div>
  );
};

export default LiveStartModal;
