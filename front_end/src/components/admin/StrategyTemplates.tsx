import { useCallback, useEffect, useMemo, useState } from "react";
import { AlertTriangle, CheckCircle, Loader2, Pencil, Plus, Trash2, X } from "lucide-react";
import Navbar from "../Navbar";
import Footer from "../Footer";
import ConfirmModal from "./ConfirmModal";
import { templatesApi } from "../../services/strategies";
import { parseApiError } from "../strategies/apiError";
import { EXCHANGES } from "../strategies/strategyLogic";
import { normDecimalSafe } from "../strategies/applyStrategyLogic";
import { useAuth } from "../../hooks/useAuth";
import type { StrategyAsset, StrategyTemplate } from "../strategies/strategyTypes";

type Banner = { type: "success" | "error"; text: string } | null;
type AssetRow = { exchange: string; symbol: string; allocation_pct: string };

const emptyAsset = (): AssetRow => ({ exchange: "binance", symbol: "", allocation_pct: "" });
const slugify = (s: string) => s.toLowerCase().trim().replace(/[^a-z0-9]+/g, "-").replace(/^-+|-+$/g, "").slice(0, 120);

interface FormState { name: string; slug: string; description: string; is_active: boolean; assets: AssetRow[] }

const emptyForm = (): FormState => ({ name: "", slug: "", description: "", is_active: true, assets: [emptyAsset()] });

/**
 * Concept v1.1 — ADMIN : créer / éditer / supprimer les stratégies PRÊTES.
 * Une stratégie = nom + ensemble d'actifs + % d'allocation du capital par actif
 * (somme = 100 %), actif/inactif. Les users appliquent, ne créent ni n'éditent.
 */
const StrategyTemplates = () => {
  const { isStaff, loading: authLoading } = useAuth();
  const [templates, setTemplates] = useState<StrategyTemplate[] | null>(null);
  const [loadError, setLoadError] = useState<string | null>(null);
  const [banner, setBanner] = useState<Banner>(null);
  const [editing, setEditing] = useState<number | null>(null);   // id en édition, -1 = création, null = fermé
  const [form, setForm] = useState<FormState>(emptyForm());
  const [busy, setBusy] = useState(false);
  const [serverErrors, setServerErrors] = useState<Record<string, string[]>>({});
  const [toDelete, setToDelete] = useState<StrategyTemplate | null>(null);
  const [deleting, setDeleting] = useState(false);

  const load = useCallback(async () => {
    try { setTemplates(await templatesApi.list()); setLoadError(null); }
    catch (err) { setLoadError(parseApiError(err).message); }
  }, []);
  useEffect(() => { void load(); }, [load]);

  const total = useMemo(() => form.assets.reduce((s, a) => s + (Number(normDecimalSafe(a.allocation_pct) ?? "0") || 0), 0), [form.assets]);
  const setAsset = (i: number, k: keyof AssetRow, v: string) => setForm((f) => ({ ...f, assets: f.assets.map((a, j) => j === i ? { ...a, [k]: v } : a) }));
  const addAsset = () => setForm((f) => ({ ...f, assets: [...f.assets, emptyAsset()] }));
  const rmAsset = (i: number) => setForm((f) => ({ ...f, assets: f.assets.filter((_, j) => j !== i) }));

  const openCreate = () => { setEditing(-1); setForm(emptyForm()); setServerErrors({}); };
  const openEdit = (t: StrategyTemplate) => {
    setEditing(t.id); setServerErrors({});
    setForm({ name: t.name, slug: t.slug, description: t.description, is_active: t.is_active,
      assets: (t.assets ?? []).map((a: StrategyAsset) => ({ exchange: a.exchange, symbol: a.symbol, allocation_pct: String(a.allocation_pct) })) });
  };
  const closeForm = () => { setEditing(null); setForm(emptyForm()); };

  const submit = async (e: React.FormEvent) => {
    e.preventDefault();
    const errors: Record<string, string[]> = {};
    if (!form.name.trim()) errors.name = ["Nom requis."];
    if (!slugify(form.slug || form.name)) errors.slug = ["Slug requis."];
    const assets = form.assets.map((a) => ({ exchange: a.exchange, symbol: a.symbol.trim().toUpperCase(), allocation_pct: normDecimalSafe(a.allocation_pct) ?? a.allocation_pct }));
    if (assets.length === 0) errors.assets = ["Au moins un actif."];
    for (const a of assets) { if (!a.symbol) { errors.assets = ["Chaque actif a besoin d'un symbole."]; break; } }
    if (Math.abs(total - 100) > 1e-9) errors.assets = [...(errors.assets ?? []), `Somme des allocations = ${total} % (doit être 100 %).`];
    setServerErrors(errors);
    if (Object.keys(errors).length) return;

    setBusy(true);
    try {
      const slug = slugify(form.slug || form.name);
      const payload = { name: form.name.trim(), slug, description: form.description, is_active: form.is_active, assets };
      if (editing === -1) { await templatesApi.create(payload); setBanner({ type: "success", text: `Stratégie « ${payload.name} » créée.` }); }
      else if (editing !== null) { await templatesApi.update(editing, payload); setBanner({ type: "success", text: `Stratégie « ${payload.name} » mise à jour.` }); }
      closeForm(); await load();
    } catch (err) {
      const p = parseApiError(err); setServerErrors(p.fields);
      if (!Object.keys(p.fields).length) setBanner({ type: "error", text: p.message });
    } finally { setBusy(false); }
  };

  const confirmDelete = async () => {
    if (!toDelete) return; setDeleting(true);
    try { await templatesApi.remove(toDelete.id); setBanner({ type: "success", text: `Stratégie « ${toDelete.name} » supprimée.` }); setToDelete(null); await load(); }
    catch (err) { setBanner({ type: "error", text: parseApiError(err).message }); setToDelete(null); }
    finally { setDeleting(false); }
  };

  const err = (k: string) => serverErrors[k]?.[0];
  const field = "w-full px-3 py-2 rounded-lg border border-gray-300 outline-none text-sm focus:border-gold disabled:opacity-50";

  return (
    <div className="bg-gray-50 min-h-screen font-body text-dark flex flex-col">
      <Navbar />
      <main className="flex-grow pt-24 pb-10 px-4 sm:px-6">
        <div className="max-w-5xl mx-auto space-y-6">
          <div className="flex items-center justify-between gap-3 flex-wrap">
            <div>
              <h1 className="text-3xl font-heading font-bold text-primary">Stratégies prêtes (admin)</h1>
              <p className="text-gray-500 text-sm">Crée les stratégies que les users pourront appliquer. Actifs + % d'allocation, somme 100 %.</p>
            </div>
            {isStaff && <button type="button" onClick={openCreate} className="inline-flex items-center gap-2 px-4 py-2 rounded-lg bg-gold hover:bg-gold-hover text-white text-sm font-bold"><Plus className="w-4 h-4" /> Nouvelle stratégie</button>}
          </div>

          {banner && <div role={banner.type === "error" ? "alert" : "status"} className={`flex items-start gap-2 rounded-lg border p-3 text-sm ${banner.type === "error" ? "bg-red-50 border-red-200 text-red-700" : "bg-green-50 border-green-200 text-green-700"}`}>{banner.type === "error" ? <AlertTriangle className="w-4 h-4 mt-0.5" /> : <CheckCircle className="w-4 h-4 mt-0.5" />}<span>{banner.text}</span></div>}

          {!authLoading && !isStaff && <p role="alert" className="text-sm text-red-600 bg-red-50 border border-red-200 rounded-lg p-3">Réservé aux administrateurs (`is_staff`). Le serveur renverra 403.</p>}

          {loadError && <p role="alert" className="text-sm text-red-600">{loadError}</p>}
          {!loadError && templates === null && <p role="status" className="flex items-center gap-2 text-sm text-gray-500"><Loader2 className="w-4 h-4 animate-spin" /> Chargement…</p>}

          <div className="space-y-3">
            {(templates ?? []).map((t) => (
              <article key={t.id} className="bg-white rounded-xl shadow-sm border border-gray-100 p-4">
                <div className="flex items-start justify-between gap-3 flex-wrap">
                  <div className="space-y-1">
                    <p className="flex items-center gap-2 flex-wrap"><span className="font-bold text-primary text-lg">{t.name}</span><span className="text-xs font-mono text-gray-400">{t.slug}</span><span className={`text-[11px] font-bold px-2 py-0.5 rounded ${t.is_active ? "bg-green-100 text-green-700" : "bg-gray-100 text-gray-500"}`}>{t.is_active ? "Active" : "Inactive"}</span></p>
                    {t.description && <p className="text-xs text-gray-500">{t.description}</p>}
                    <ul className="text-xs text-gray-600 space-y-0.5">{(t.assets ?? []).map((a, i) => <li key={i} className="font-mono">{a.exchange} {a.symbol} — {a.allocation_pct}%</li>)}<li className="text-gray-400">Somme {t.total_allocation_pct}%</li></ul>
                  </div>
                  {isStaff && <div className="flex gap-2">
                    <button type="button" onClick={() => openEdit(t)} aria-label={`Modifier ${t.name}`} className="p-2 rounded-lg border border-gray-300 text-gray-600 hover:bg-gray-50"><Pencil className="w-4 h-4" /></button>
                    <button type="button" onClick={() => setToDelete(t)} aria-label={`Supprimer ${t.name}`} className="p-2 rounded-lg border border-red-300 text-red-600 hover:bg-red-50"><Trash2 className="w-4 h-4" /></button>
                  </div>}
                </div>
              </article>
            ))}
          </div>
        </div>
      </main>
      <Footer />

      {editing !== null && (
        <div className="fixed inset-0 z-50 flex items-center justify-center bg-black/50 p-4 overflow-y-auto">
          <form onSubmit={submit} noValidate className="bg-white rounded-xl shadow-2xl max-w-2xl w-full p-6 space-y-4">
            <div className="flex items-center justify-between"><h2 className="text-lg font-heading font-bold text-primary">{editing === -1 ? "Nouvelle stratégie" : "Modifier la stratégie"}</h2><button type="button" onClick={closeForm} className="p-1 text-gray-400 hover:text-gray-700"><X className="w-5 h-5" /></button></div>

            <div className="grid sm:grid-cols-2 gap-3">
              <div><label className="block text-sm font-bold mb-1" htmlFor="t-name">Nom</label><input id="t-name" value={form.name} disabled={busy} onChange={(e) => setForm((f) => ({ ...f, name: e.target.value }))} className={field} />{err("name") && <p role="alert" className="text-xs text-red-600">{err("name")}</p>}</div>
              <div><label className="block text-sm font-bold mb-1" htmlFor="t-slug">Slug</label><input id="t-slug" value={form.slug} disabled={busy} placeholder={slugify(form.name)} onChange={(e) => setForm((f) => ({ ...f, slug: e.target.value }))} className={field} />{err("slug") && <p role="alert" className="text-xs text-red-600">{err("slug")}</p>}</div>
            </div>
            <div><label className="block text-sm font-bold mb-1" htmlFor="t-desc">Description</label><textarea id="t-desc" value={form.description} disabled={busy} onChange={(e) => setForm((f) => ({ ...f, description: e.target.value }))} className={field} rows={2} /></div>
            <label className="flex items-center gap-2 text-sm"><input type="checkbox" checked={form.is_active} disabled={busy} onChange={(e) => setForm((f) => ({ ...f, is_active: e.target.checked }))} /> Active (applicable par les users)</label>

            <fieldset className="space-y-2">
              <legend className="text-sm font-bold">Actifs & allocation du capital</legend>
              {form.assets.map((a, i) => (
                <div key={i} className="grid grid-cols-12 gap-2 items-center">
                  <select aria-label="Exchange" value={a.exchange} disabled={busy} onChange={(e) => setAsset(i, "exchange", e.target.value)} className={`${field} col-span-3`}>{EXCHANGES.map((x) => <option key={x.id} value={x.id}>{x.label}</option>)}</select>
                  <input aria-label="Symbole" value={a.symbol} disabled={busy} placeholder="BTC/USDT" onChange={(e) => setAsset(i, "symbol", e.target.value)} className={`${field} col-span-5 font-mono`} />
                  <input aria-label="Allocation %" inputMode="decimal" value={a.allocation_pct} disabled={busy} placeholder="%" onChange={(e) => setAsset(i, "allocation_pct", e.target.value)} className={`${field} col-span-3 font-mono`} />
                  <button type="button" onClick={() => rmAsset(i)} disabled={busy || form.assets.length === 1} className="col-span-1 p-2 text-red-500 hover:bg-red-50 rounded-lg disabled:opacity-30" aria-label="Retirer l'actif"><X className="w-4 h-4" /></button>
                </div>
              ))}
              <div className="flex items-center justify-between">
                <button type="button" onClick={addAsset} disabled={busy} className="text-sm font-bold text-primary hover:underline inline-flex items-center gap-1"><Plus className="w-3 h-3" /> Ajouter un actif</button>
                <span className={`text-sm font-bold ${Math.abs(total - 100) < 1e-9 ? "text-green-600" : "text-red-600"}`}>Somme : {total} %</span>
              </div>
              {err("assets") && <p role="alert" className="text-xs text-red-600">{err("assets")}</p>}
            </fieldset>

            {serverErrors.detail && <p role="alert" className="text-sm text-red-600">{(serverErrors.detail as string[])[0] ?? String(serverErrors.detail)}</p>}
            <div className="flex justify-end gap-3 pt-2">
              <button type="button" onClick={closeForm} disabled={busy} className="px-4 py-2 rounded-lg border border-gray-300 text-gray-700 text-sm font-bold hover:bg-gray-50 disabled:opacity-50">Annuler</button>
              <button type="submit" disabled={busy || Math.abs(total - 100) > 1e-9} className="px-4 py-2 rounded-lg bg-gold hover:bg-gold-hover text-white text-sm font-bold disabled:opacity-50">{busy ? "…" : editing === -1 ? "Créer" : "Enregistrer"}</button>
            </div>
          </form>
        </div>
      )}

      {toDelete && (
        <ConfirmModal title="Supprimer la stratégie prête" confirmLabel="Supprimer" busy={deleting} onConfirm={confirmDelete} onCancel={() => setToDelete(null)}>
          <p><strong>{toDelete.name}</strong> sera supprimée. Refusé si des users l'appliquent déjà.</p>
        </ConfirmModal>
      )}
    </div>
  );
};

export default StrategyTemplates;
