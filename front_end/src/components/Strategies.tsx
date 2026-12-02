import { useCallback, useEffect, useMemo, useState } from "react";
import { Link } from "react-router-dom";
import { AlertTriangle, CheckCircle, KeyRound, Layers, Loader2, Play, Square, Plus, Minus, Trash2 } from "lucide-react";
import Navbar from "./Navbar";
import Footer from "./Footer";
import ConfirmModal from "./admin/ConfirmModal";
import ApplyStrategyModal from "./strategies/ApplyStrategyModal";
import { exchangesApi } from "../services/exchanges";
import { appliedApi, templatesApi, strategiesApi } from "../services/strategies";
import { parseApiError } from "./strategies/apiError";
import { fmtAmount, fmtDate } from "./strategies/strategyLogic";
import { normDecimalSafe } from "./strategies/applyStrategyLogic";
import type { AppliedStrategy, Connection, PositionRow, StrategyTemplate } from "./strategies/strategyTypes";

type Banner = { type: "success" | "error"; text: string } | null;

/**
 * Concept v1.1 : « Mes stratégies ». Tu appliques une stratégie PRÊTE (créée par
 * un admin : actifs + % alloc). Tu règles seulement ton capital réservé, ton mode,
 * ta connexion (live), et tu démarres/arrêtes. Le reliquat reste sur ton compte.
 */
const Strategies = () => {
  const [applied, setApplied] = useState<AppliedStrategy[] | null>(null);
  const [templates, setTemplates] = useState<StrategyTemplate[]>([]);
  const [connections, setConnections] = useState<Connection[]>([]);
  const [positions, setPositions] = useState<PositionRow[]>([]);
  const [loadError, setLoadError] = useState<string | null>(null);
  const [banner, setBanner] = useState<Banner>(null);
  const [busyId, setBusyId] = useState<number | null>(null);

  const [applyOpen, setApplyOpen] = useState(false);
  const [applyBusy, setApplyBusy] = useState(false);
  const [applyErrors, setApplyErrors] = useState<Record<string, string[]>>({});

  const [capitalFor, setCapitalFor] = useState<AppliedStrategy | null>(null);
  const [capitalInput, setCapitalInput] = useState("");
  const [capitalBusy, setCapitalBusy] = useState(false);

  const [toDelete, setToDelete] = useState<AppliedStrategy | null>(null);
  const [deleting, setDeleting] = useState(false);

  const load = useCallback(async () => {
    try {
      const [app, tpl, conns, pos] = await Promise.all([
        appliedApi.list(), templatesApi.list(), exchangesApi.listConnections(), strategiesApi.positions(),
      ]);
      setApplied(app); setTemplates(tpl); setConnections(conns); setPositions(pos); setLoadError(null);
    } catch (err) { setLoadError(parseApiError(err).message); }
  }, []);

  useEffect(() => { void load(); }, [load]);

  const submitApply = async (input: { template: number; mode: "test" | "live"; exchange_connection: number | null; allocated_amount: string }) => {
    setApplyBusy(true); setApplyErrors({});
    try {
      await appliedApi.apply(input);
      setBanner({ type: "success", text: input.mode === "live"
        ? "Stratégie appliquée en LIVE, arrêtée. Démarre-la avec confirmation."
        : "Stratégie appliquée en mode test (papier)." });
      setApplyOpen(false); await load();
    } catch (err) {
      const p = parseApiError(err); setApplyErrors(p.fields);
      if (!Object.keys(p.fields).length) setBanner({ type: "error", text: p.message });
    } finally { setApplyBusy(false); }
  };

  const start = async (a: AppliedStrategy) => {
    setBusyId(a.id);
    try {
      await appliedApi.start(a.id, a.mode === "live");   // live : confirmation explicite
      setBanner({ type: "success", text: `${a.template_name} démarrée${a.mode === "live" ? " en LIVE" : " (test)"}.` });
      await load();
    } catch (err) { setBanner({ type: "error", text: parseApiError(err).message }); }
    finally { setBusyId(null); }
  };

  const stop = async (a: AppliedStrategy) => {
    setBusyId(a.id);
    try { await appliedApi.stop(a.id); setBanner({ type: "success", text: `${a.template_name} arrêtée. Rien n'est vendu.` }); await load(); }
    catch (err) { setBanner({ type: "error", text: parseApiError(err).message }); }
    finally { setBusyId(null); }
  };

  const openCapital = (a: AppliedStrategy) => { setCapitalFor(a); setCapitalInput(a.allocated_amount); };
  const saveCapital = async () => {
    if (!capitalFor) return;
    const amt = normDecimalSafe(capitalInput);
    if (amt === null || Number(amt) < 0) { setBanner({ type: "error", text: "Montant ≥ 0 attendu." }); return; }
    setCapitalBusy(true);
    try { await appliedApi.setAmount(capitalFor.id, amt); setBanner({ type: "success", text: "Capital mis à jour. Le reliquat reste sur ton compte." }); setCapitalFor(null); await load(); }
    catch (err) { setBanner({ type: "error", text: parseApiError(err).message }); }
    finally { setCapitalBusy(false); }
  };

  const confirmDelete = async () => {
    if (!toDelete) return;
    setDeleting(true);
    try { await appliedApi.remove(toDelete.id); setBanner({ type: "success", text: "Stratégie retirée." }); setToDelete(null); await load(); }
    catch (err) { setBanner({ type: "error", text: parseApiError(err).message }); setToDelete(null); }
    finally { setDeleting(false); }
  };

  const positionsFor = (a: AppliedStrategy) => positions.filter((p) => a.runtime.some((r) => r.id === p.strategy_config));
  const activeCount = useMemo(() => (applied ?? []).filter((a) => a.is_active).length, [applied]);

  return (
    <div className="bg-gray-50 min-h-screen font-body text-dark flex flex-col">
      <Navbar />
      <main className="flex-grow pt-24 pb-10 px-4 sm:px-6">
        <div className="max-w-6xl mx-auto space-y-6">
          <div className="flex items-center justify-between gap-3 flex-wrap">
            <div className="flex items-center gap-3">
              <div className="p-3 bg-white rounded-lg shadow-sm border border-gray-100"><Layers className="w-6 h-6 text-gold" /></div>
              <div>
                <h1 className="text-3xl font-heading font-bold text-primary">Mes stratégies</h1>
                <p className="text-gray-500 text-sm">Applique une stratégie prête à l'emploi. {activeCount} active(s).</p>
              </div>
            </div>
            <div className="flex gap-2">
              <Link to="/connections" className="inline-flex items-center gap-2 px-4 py-2 rounded-lg border border-gray-300 bg-white text-sm font-bold text-primary hover:bg-gray-50"><KeyRound className="w-4 h-4" /> Connexions</Link>
              <button type="button" onClick={() => { setApplyErrors({}); setApplyOpen(true); }} className="inline-flex items-center gap-2 px-4 py-2 rounded-lg bg-gold hover:bg-gold-hover text-white text-sm font-bold"><Plus className="w-4 h-4" /> Appliquer une stratégie</button>
            </div>
          </div>

          <p className="text-xs text-gray-500 bg-white border border-gray-100 rounded-lg p-3">
            Une stratégie est <strong>créée par un admin</strong> (actifs + % d'allocation, somme 100 %). Tu règles seulement <strong>ton capital réservé</strong>, ton mode et (en live) ta connexion. <strong>Le reliquat reste sur ton compte.</strong> Scan toutes les 4 h. Le mode <strong>test</strong> n'envoie aucun ordre réel.
          </p>

          {banner && (
            <div role={banner.type === "error" ? "alert" : "status"} className={`flex items-start gap-2 rounded-lg border p-3 text-sm ${banner.type === "error" ? "bg-red-50 border-red-200 text-red-700" : "bg-green-50 border-green-200 text-green-700"}`}>
              {banner.type === "error" ? <AlertTriangle className="w-4 h-4 mt-0.5 shrink-0" /> : <CheckCircle className="w-4 h-4 mt-0.5 shrink-0" />}<span>{banner.text}</span>
            </div>
          )}

          {loadError && <p role="alert" className="text-sm text-red-600">{loadError}</p>}
          {!loadError && applied === null && <p role="status" className="flex items-center gap-2 text-sm text-gray-500"><Loader2 className="w-4 h-4 animate-spin" /> Chargement…</p>}
          {applied && applied.length === 0 && (
            <div className="bg-white rounded-xl border border-gray-100 p-10 text-center text-sm text-gray-400">
              Aucune stratégie appliquée. {templates.length === 0 ? "Aucune stratégie prête n'est disponible pour le moment." : "Clique sur « Appliquer une stratégie »."}
            </div>
          )}

          <div className="space-y-3">
            {(applied ?? []).map((a) => {
              const busy = busyId === a.id;
              const rows = positionsFor(a);
              return (
                <article key={a.id} aria-label={`Stratégie ${a.template_name}`} className="bg-white rounded-xl shadow-sm border border-gray-100 p-4">
                  <div className="flex items-start justify-between gap-3 flex-wrap">
                    <div className="space-y-1">
                      <p className="flex items-center gap-2 flex-wrap">
                        <span className="font-bold text-primary text-lg">{a.template_name}</span>
                        <span className={`text-[11px] font-bold px-2 py-0.5 rounded border ${a.mode === "live" ? "bg-red-50 text-red-700 border-red-200" : "bg-blue-50 text-blue-700 border-blue-200"}`}>{a.mode === "live" ? "Live" : "Test"}</span>
                        <span className={`text-[11px] font-bold px-2 py-0.5 rounded ${a.is_active ? "bg-green-100 text-green-700" : "bg-gray-100 text-gray-500"}`}>{a.is_active ? "Active" : "Arrêtée"}</span>
                      </p>
                      <p className="text-xs text-gray-500">Capital réservé {fmtAmount(a.allocated_amount)} · connexion {a.connector_required ? (a.exchange_connection ? `#${a.exchange_connection}` : "requise (live)") : "aucune (papier)"}</p>
                      <ul className="text-xs text-gray-600 space-y-0.5">
                        {a.per_asset_amounts.map((p, i) => <li key={i} className="font-mono">{p.exchange} {p.symbol} — {p.allocation_pct}% → {fmtAmount(p.amount)}</li>)}
                      </ul>
                      <p className="text-xs text-gray-400">Positions : {rows.filter((p) => !p.is_fully_closed).length} ouvertes · {rows.filter((p) => p.is_fully_closed).length} fermées · {fmtDate(rows[0]?.first_buy_at ?? null)}</p>
                    </div>

                    <div className="flex gap-2 flex-wrap items-center">
                      {!a.is_active ? (
                        <button type="button" onClick={() => start(a)} disabled={busy} aria-label={`Démarrer ${a.template_name}`} className="inline-flex items-center gap-1 px-3 py-1.5 rounded-lg bg-green-600 hover:bg-green-700 text-white text-sm font-bold disabled:opacity-50"><Play className="w-4 h-4" /> Démarrer</button>
                      ) : (
                        <button type="button" onClick={() => stop(a)} disabled={busy} aria-label={`Arrêter ${a.template_name}`} className="inline-flex items-center gap-1 px-3 py-1.5 rounded-lg bg-orange-500 hover:bg-orange-600 text-white text-sm font-bold disabled:opacity-50"><Square className="w-4 h-4" /> Arrêter</button>
                      )}
                      <button type="button" onClick={() => openCapital(a)} disabled={busy} aria-label={`Capital ${a.template_name}`} className="inline-flex items-center gap-1 px-3 py-1.5 rounded-lg border border-gray-300 text-primary text-sm font-bold hover:bg-gray-50 disabled:opacity-40" title="Réserver plus / retirer du capital"><Plus className="w-3 h-3" /><Minus className="w-3 h-3" /> Capital</button>
                      <button type="button" onClick={() => setToDelete(a)} disabled={busy || a.is_active} aria-label={`Retirer ${a.template_name}`} title={a.is_active ? "Arrête d'abord" : "Retirer la stratégie"} className="p-2 rounded-lg border border-red-300 text-red-600 hover:bg-red-50 disabled:opacity-40"><Trash2 className="w-4 h-4" /></button>
                    </div>
                  </div>
                </article>
              );
            })}
          </div>
        </div>
      </main>
      <Footer />

      {applyOpen && <ApplyStrategyModal templates={templates} connections={connections} busy={applyBusy} serverErrors={applyErrors} onApply={submitApply} onCancel={() => setApplyOpen(false)} />}

      {capitalFor && (
        <div className="fixed inset-0 z-50 flex items-center justify-center bg-black/50 p-4">
          <div role="dialog" aria-modal="true" aria-labelledby="cap-title" className="bg-white rounded-xl shadow-2xl max-w-sm w-full p-6 space-y-4">
            <h2 id="cap-title" className="text-lg font-heading font-bold text-primary">Capital réservé — {capitalFor.template_name}</h2>
            <p className="text-xs text-gray-500">Montant réservé à la stratégie. <strong>Ajouter = réserver plus ; baisser = retirer.</strong> Le reliquat non alloué reste sur ton compte. Rien d'autre modifiable.</p>
            <input aria-label="Montant réservé" inputMode="decimal" value={capitalInput} onChange={(e) => setCapitalInput(e.target.value)} className="w-full px-3 py-2 rounded-lg border border-gray-300 font-mono text-sm outline-none focus:border-gold" />
            <p className="text-xs text-gray-400">Répartition : {capitalFor.per_asset_amounts.map((p) => p.allocation_pct + "% " + p.symbol).join(", ")}</p>
            <div className="flex justify-end gap-3">
              <button type="button" onClick={() => setCapitalFor(null)} disabled={capitalBusy} className="px-4 py-2 rounded-lg border border-gray-300 text-gray-700 text-sm font-bold hover:bg-gray-50 disabled:opacity-50">Annuler</button>
              <button type="button" onClick={saveCapital} disabled={capitalBusy} className="px-4 py-2 rounded-lg bg-gold hover:bg-gold-hover text-white text-sm font-bold disabled:opacity-50">{capitalBusy ? "…" : "Enregistrer"}</button>
            </div>
          </div>
        </div>
      )}

      {toDelete && (
        <ConfirmModal title="Retirer la stratégie" confirmLabel="Retirer" busy={deleting} onConfirm={confirmDelete} onCancel={() => setToDelete(null)}>
          <p><strong>{toDelete.template_name}</strong> sera retirée. Les positions déjà ouvertes restent sur l'exchange (rien n'est vendu). La stratégie prête reste disponible pour être réappliquée.</p>
        </ConfirmModal>
      )}
    </div>
  );
};

export default Strategies;
