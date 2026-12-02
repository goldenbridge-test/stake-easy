import { useEffect, useMemo, useRef, useState } from "react";
import { Link } from "react-router-dom";
import type { AppliedMode, Connection, StrategyTemplate } from "./strategyTypes";
import { connectionLabel, normDecimalSafe, quoteOf } from "./applyStrategyLogic";

interface Props {
  templates: StrategyTemplate[];
  connections: Connection[];
  busy: boolean;
  serverErrors?: Record<string, string[]>;
  onApply: (input: { template: number; mode: AppliedMode; exchange_connection: number | null; allocated_amount: string }) => void;
  onCancel: () => void;
}

const field = "w-full px-3 py-2 rounded-lg border outline-none text-sm focus:border-gold disabled:opacity-50";

/**
 * Concept v1.1 : le user choisit une stratégie PRÊTE (admin), son mode, sa
 * connexion (obligatoire live) et le MONTANT réservé. Il ne crée/édite rien
 * sur les actifs ni l'allocation. Le reliquat reste sur son compte.
 */
const ApplyStrategyModal = ({ templates, connections, busy, serverErrors, onApply, onCancel }: Props) => {
  const [templateId, setTemplateId] = useState<string>(templates[0] ? String(templates[0].id) : "");
  const [mode, setMode] = useState<AppliedMode>("test");
  const [conn, setConn] = useState<string>("");
  const [amount, setAmount] = useState<string>("1000");
  const [errors, setErrors] = useState<Record<string, string>>({});
  const ref = useRef<HTMLDivElement>(null);

  useEffect(() => { ref.current?.focus(); }, []);
  useEffect(() => {
    const onKey = (e: KeyboardEvent) => { if (e.key === "Escape" && !busy) onCancel(); };
    window.addEventListener("keydown", onKey);
    return () => window.removeEventListener("keydown", onKey);
  }, [busy, onCancel]);

  const template = templates.find((t) => String(t.id) === templateId);
  const live = mode === "live";
  const exchanges = useMemo(() => new Set((template?.assets ?? []).map((a) => a.exchange)), [template]);
  const forLive = connections.filter((c) => c.is_active && exchanges.has(c.exchange));
  const err = (k: string) => errors[k] ?? serverErrors?.[k]?.[0];

  // allocation du montant par actif (aperçu)
  const preview = useMemo(() => {
    if (!template) return [];
    const n = Number(normDecimalSafe(amount) ?? "0") || 0;
    const ordered = [...template.assets].sort((a, b) => a.exchange.localeCompare(b.exchange) || a.symbol.localeCompare(b.symbol));
    let acc = 0;
    return ordered.map((a, i) => {
      const share = i === ordered.length - 1 ? n - acc : Math.round((n * Number(a.allocation_pct) / 100) * 1e10) / 1e10;
      if (i !== ordered.length - 1) acc += share;
      return { ...a, amount: share };
    });
  }, [template, amount]);

  const submit = (e: React.FormEvent) => {
    e.preventDefault();
    const found: Record<string, string> = {};
    if (!templateId) found.template = "Choisis une stratégie.";
    const amt = normDecimalSafe(amount);
    if (amt === null || Number(amt) < 0) found.allocated_amount = "Un montant ≥ 0 est attendu.";
    if (live && !conn) found.exchange_connection = "Une connexion exchange active est requise en live.";
    setErrors(found);
    if (Object.keys(found).length === 0) {
      onApply({ template: Number(templateId), mode, exchange_connection: conn ? Number(conn) : null, allocated_amount: amt ?? amount });
    }
  };

  return (
    <div className="fixed inset-0 z-50 flex items-center justify-center bg-black/50 p-4 overflow-y-auto">
      <div ref={ref} tabIndex={-1} role="dialog" aria-modal="true" aria-labelledby="apply-strategy-title" className="bg-white rounded-xl shadow-2xl max-w-lg w-full p-6 outline-none">
        <h2 id="apply-strategy-title" className="text-lg font-heading font-bold text-primary mb-1">Appliquer une stratégie</h2>
        <p className="text-xs text-gray-500 mb-4">Stratégie prête à l'emploi. Tu règles seulement ton capital, ton mode et (en live) ta connexion. Rien sur les actifs ni l'allocation. Le reliquat reste sur ton compte.</p>
        <form onSubmit={submit} noValidate className="space-y-4">
          <div>
            <label htmlFor="a-template" className="block text-sm font-bold mb-1">Stratégie</label>
            <select id="a-template" value={templateId} disabled={busy || templates.length === 0} onChange={(e) => setTemplateId(e.target.value)} className={`${field} border-gray-300`}>
              {templates.length === 0 && <option value="">Aucune stratégie disponible</option>}
              {templates.map((t) => <option key={t.id} value={t.id}>{t.name}</option>)}
            </select>
            {err("template") && <p role="alert" className="text-xs text-red-600 mt-1">{err("template")}</p>}
            {template && template.assets.length > 0 && (
              <ul className="mt-2 space-y-1 text-xs text-gray-600">
                {template.assets.map((a, i) => <li key={i} className="font-mono">{a.exchange} {a.symbol} — {a.allocation_pct}%</li>)}
                <li className="text-gray-400">Somme {template.total_allocation_pct}%</li>
              </ul>
            )}
          </div>

          <fieldset className="space-y-2">
            <legend className="text-sm font-bold mb-1">Mode</legend>
            {(["test", "live"] as const).map((m) => (
              <label key={m} className={`flex items-start gap-2 rounded-lg border p-3 text-sm cursor-pointer ${mode === m ? (m === "live" ? "border-red-300 bg-red-50" : "border-blue-300 bg-blue-50") : "border-gray-200"}`}>
                <input type="radio" name="mode" value={m} checked={mode === m} disabled={busy} onChange={() => { setMode(m); setConn(""); }} className="mt-0.5" />
                <span><strong>{m === "test" ? "Test (papier)" : "Live"}</strong>
                  <span className="block text-xs text-gray-600">{m === "test" ? "Simulation, aucun ordre réel." : "Ordres RÉELS. Connexion requise. Créée arrêtée ; démarrer avec confirmation."}</span></span>
              </label>
            ))}
          </fieldset>

          <div>
            <label htmlFor="a-amount" className="block text-sm font-bold mb-1">Montant réservé{template ? ` (${quoteOf(template.assets[0]?.symbol ?? "")})` : ""}</label>
            <input id="a-amount" inputMode="decimal" value={amount} disabled={busy} onChange={(e) => setAmount(e.target.value)} className={`${field} font-mono ${err("allocated_amount") ? "border-red-400 bg-red-50" : "border-gray-300"}`} />
            {err("allocated_amount") && <p role="alert" className="text-xs text-red-600 mt-1">{err("allocated_amount")}</p>}
            <p className="text-xs text-gray-500 mt-1">Tu peux ajouter/retirer du capital ensuite. Le reliquat non alloué n'est pas touché.</p>
          </div>

          {preview.length > 0 && Number(normDecimalSafe(amount) ?? "0") > 0 && (
            <div className="rounded-lg bg-gray-50 border border-gray-100 p-3 text-xs">
              <p className="font-bold text-gray-600 mb-1">Répartition (aperçu)</p>
              {preview.map((a, i) => <p key={i} className="font-mono">{a.symbol} — {a.allocation_pct}% → {a.amount.toLocaleString("fr-FR", { maximumFractionDigits: 4 })}</p>)}
            </div>
          )}

          <div>
            <label htmlFor="a-conn" className="block text-sm font-bold mb-1">Connexion exchange{live ? "" : " (facultative en papier)"}</label>
            <select id="a-conn" value={conn} disabled={busy} onChange={(e) => setConn(e.target.value)} className={`${field} ${err("exchange_connection") ? "border-red-400 bg-red-50" : "border-gray-300"}`}>
              <option value="">{live ? "Choisir…" : "Aucune (papier)"}</option>
              {forLive.map((c) => <option key={c.id} value={c.id}>{connectionLabel(c)}</option>)}
            </select>
            {live && forLive.length === 0 && <p className="text-xs text-gray-500 mt-1">Aucune connexion active. <Link to="/connections" className="underline text-primary font-bold">Ajouter une connexion</Link></p>}
            {err("exchange_connection") && <p role="alert" className="text-xs text-red-600 mt-1">{err("exchange_connection")}</p>}
          </div>

          {serverErrors && Object.entries(serverErrors).filter(([k]) => !["template", "allocated_amount", "exchange_connection", "mode"].includes(k)).map(([k, v]) => <p key={k} role="alert" className="text-sm text-red-600">{v[0]}</p>)}

          <div className="flex justify-end gap-3 pt-2">
            <button type="button" onClick={onCancel} disabled={busy} className="px-4 py-2 rounded-lg border border-gray-300 text-gray-700 hover:bg-gray-50 text-sm font-bold disabled:opacity-50">Annuler</button>
            <button type="submit" disabled={busy || templates.length === 0} className="px-4 py-2 rounded-lg bg-gold hover:bg-gold-hover text-white text-sm font-bold disabled:opacity-50">{busy ? "En cours…" : "Appliquer"}</button>
          </div>
        </form>
      </div>
    </div>
  );
};

export default ApplyStrategyModal;
