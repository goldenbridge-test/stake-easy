import { useEffect, useRef, useState } from "react";
import { Link } from "react-router-dom";
import {
  EMPTY_STRATEGY_FORM, EXCHANGES, MODE_LABEL, connectionLabel, validateStrategyForm,
  type StrategyForm,
} from "./strategyLogic";
import type { Asset, Connection, Strategy } from "./strategyTypes";

interface Props {
  /** Stratégie à modifier ; absente = création. */
  editing?: Strategy;
  connections: Connection[];
  assets: Asset[];
  assetsLoading: boolean;
  busy: boolean;
  serverErrors: Record<string, string[]>;
  onExchangeChange: (exchange: string) => void;
  onSubmit: (form: StrategyForm) => void;
  onCancel: () => void;
}

const field = "w-full px-3 py-2 rounded-lg border outline-none text-sm focus:border-gold disabled:opacity-50";

const StrategyFormModal = ({ editing, connections, assets, assetsLoading, busy, serverErrors, onExchangeChange, onSubmit, onCancel }: Props) => {
  const [form, setForm] = useState<StrategyForm>(
    editing
      ? { mode: editing.mode, exchange: editing.exchange, symbol: editing.symbol, balance_quote: editing.balance_quote,
          discount_pct: editing.discount_pct, exchange_connection: editing.exchange_connection ? String(editing.exchange_connection) : "", start_now: false }
      : EMPTY_STRATEGY_FORM,
  );
  const [errors, setErrors] = useState<Record<string, string>>({});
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

  const set = <K extends keyof StrategyForm>(key: K, value: StrategyForm[K]) => {
    setForm((f) => ({ ...f, [key]: value }));
    setErrors((e) => {
      const next = { ...e };
      delete next[key];
      return next;
    });
  };

  const changeExchange = (exchange: string) => {
    setForm((f) => ({ ...f, exchange, symbol: "", exchange_connection: "" }));
    onExchangeChange(exchange);
  };

  const eligible = assets.filter((a) => a.has_sufficient_history);
  const forExchange = connections.filter((c) => c.exchange === form.exchange && c.is_active);
  const err = (key: string) => errors[key] ?? serverErrors[key]?.[0];
  const live = form.mode === "live";

  const submit = (e: React.FormEvent) => {
    e.preventDefault();
    const found = validateStrategyForm(form, !!editing);
    setErrors(found);
    if (Object.keys(found).length === 0) onSubmit(form);
  };

  const showError = (key: string) => err(key) && <p role="alert" className="text-xs text-red-600 mt-1">{err(key)}</p>;
  const border = (key: string) => (err(key) ? "border-red-400 bg-red-50" : "border-gray-300");

  return (
    <div className="fixed inset-0 z-50 flex items-center justify-center bg-black/50 p-4 overflow-y-auto">
      <div ref={ref} tabIndex={-1} role="dialog" aria-modal="true" aria-labelledby="strategy-form-title" className="bg-white rounded-xl shadow-2xl max-w-lg w-full p-6 outline-none">
        <h2 id="strategy-form-title" className="text-lg font-heading font-bold text-primary mb-4">
          {editing ? `Modifier ${editing.symbol}` : "Nouvelle stratégie"}
        </h2>
        <form onSubmit={submit} noValidate className="space-y-4">
          {!editing && (
            <fieldset className="space-y-2">
              <legend className="text-sm font-bold mb-1">Mode</legend>
              {(["test", "live"] as const).map((m) => (
                <label key={m} className={`flex items-start gap-2 rounded-lg border p-3 text-sm cursor-pointer ${form.mode === m ? (m === "live" ? "border-red-300 bg-red-50" : "border-blue-300 bg-blue-50") : "border-gray-200"}`}>
                  <input type="radio" name="mode" value={m} checked={form.mode === m} disabled={busy} onChange={() => set("mode", m)} className="mt-0.5" />
                  <span>
                    <strong>{MODE_LABEL[m]}</strong>
                    <span className="block text-xs text-gray-600">
                      {m === "test" ? "Simulation : aucun ordre réel, aucune clé API nécessaire." : "Ordres RÉELS sur ton compte exchange. Créée arrêtée ; tu la démarres ensuite avec confirmation."}
                    </span>
                  </span>
                </label>
              ))}
            </fieldset>
          )}

          {!editing && (
            <div className="grid grid-cols-1 sm:grid-cols-2 gap-4">
              <div>
                <label htmlFor="s-exchange" className="block text-sm font-bold mb-1">Exchange</label>
                <select id="s-exchange" value={form.exchange} disabled={busy} onChange={(e) => changeExchange(e.target.value)} className={`${field} border-gray-300`}>
                  {EXCHANGES.map((x) => <option key={x.id} value={x.id}>{x.label}</option>)}
                </select>
              </div>
              <div>
                <label htmlFor="s-symbol" className="block text-sm font-bold mb-1">Actif</label>
                <select id="s-symbol" value={form.symbol} disabled={busy || assetsLoading} onChange={(e) => set("symbol", e.target.value)} className={`${field} ${border("symbol")}`}>
                  <option value="">{assetsLoading ? "Chargement…" : "Choisir…"}</option>
                  {eligible.map((a) => <option key={a.symbol} value={a.symbol}>{a.symbol} ({a.history_days} j d'historique)</option>)}
                </select>
                {!assetsLoading && eligible.length === 0 && <p className="text-xs text-gray-500 mt-1">Aucun actif avec 365 jours d'historique sur cet exchange.</p>}
                {showError("symbol")}
              </div>
            </div>
          )}

          <div className="grid grid-cols-1 sm:grid-cols-2 gap-4">
            <div>
              <label htmlFor="s-capital" className="block text-sm font-bold mb-1">Capital ({editing ? editing.symbol.split("/")[1] : "devise de cotation"})</label>
              <input id="s-capital" inputMode="decimal" value={form.balance_quote} disabled={busy} onChange={(e) => set("balance_quote", e.target.value)} className={`${field} font-mono ${border("balance_quote")}`} />
              {showError("balance_quote")}
            </div>
            <div>
              <label htmlFor="s-discount" className="block text-sm font-bold mb-1">Discount (%)</label>
              <input id="s-discount" inputMode="decimal" value={form.discount_pct} disabled={busy} onChange={(e) => set("discount_pct", e.target.value)} className={`${field} font-mono ${border("discount_pct")}`} />
              {showError("discount_pct")}
            </div>
          </div>

          <div>
            <label htmlFor="s-conn" className="block text-sm font-bold mb-1">Connexion exchange{live ? "" : " (facultative en papier)"}</label>
            <select id="s-conn" value={form.exchange_connection} disabled={busy} onChange={(e) => set("exchange_connection", e.target.value)} className={`${field} ${border("exchange_connection")}`}>
              <option value="">{live ? "Choisir…" : "Aucune (papier)"}</option>
              {forExchange.map((c) => <option key={c.id} value={c.id}>{connectionLabel(c)}</option>)}
            </select>
            {live && forExchange.length === 0 && (
              <p className="text-xs text-gray-500 mt-1">Aucune connexion active pour cet exchange. <Link to="/connections" className="underline text-primary font-bold">Ajouter une connexion</Link></p>
            )}
            {showError("exchange_connection")}
          </div>

          {!editing && !live && (
            <label className="flex items-center gap-2 text-sm">
              <input type="checkbox" checked={form.start_now} disabled={busy} onChange={(e) => set("start_now", e.target.checked)} /> Démarrer tout de suite
            </label>
          )}

          {Object.entries(serverErrors).filter(([k]) => !["symbol", "balance_quote", "discount_pct", "exchange_connection", "exchange"].includes(k)).map(([k, v]) => (
            <p key={k} role="alert" className="text-sm text-red-600">{v[0]}</p>
          ))}

          <div className="flex justify-end gap-3 pt-2">
            <button type="button" onClick={onCancel} disabled={busy} className="px-4 py-2 rounded-lg border border-gray-300 text-gray-700 hover:bg-gray-50 text-sm font-bold disabled:opacity-50">Annuler</button>
            <button type="submit" disabled={busy} className="px-4 py-2 rounded-lg bg-gold hover:bg-gold-hover text-white text-sm font-bold disabled:opacity-50">
              {busy ? "En cours…" : editing ? "Enregistrer" : "Créer"}
            </button>
          </div>
        </form>
      </div>
    </div>
  );
};

export default StrategyFormModal;
