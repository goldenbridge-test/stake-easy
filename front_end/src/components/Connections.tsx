import { useCallback, useEffect, useState } from "react";
import { Link } from "react-router-dom";
import { AlertTriangle, ArrowLeft, CheckCircle, KeyRound, Loader2, ShieldCheck, Trash2 } from "lucide-react";
import Navbar from "./Navbar";
import Footer from "./Footer";
import ConfirmModal from "./admin/ConfirmModal";
import { exchangesApi } from "../services/exchanges";
import { parseApiError } from "./strategies/apiError";
import {
  EMPTY_CONNECTION_FORM, EXCHANGES, fmtDate, toConnectionPayload, validateConnectionForm,
  type ConnectionForm,
} from "./strategies/strategyLogic";
import type { Connection, ConnectionTest } from "./strategies/strategyTypes";

type Banner = { type: "success" | "error"; text: string } | null;
type TestState = { loading: boolean; result?: ConnectionTest; error?: string };

const input = "w-full px-3 py-2 rounded-lg border outline-none text-sm focus:border-gold disabled:opacity-50";

const Connections = () => {
  const [connections, setConnections] = useState<Connection[] | null>(null);
  const [loadError, setLoadError] = useState<string | null>(null);
  const [form, setForm] = useState<ConnectionForm>(EMPTY_CONNECTION_FORM);
  const [fieldErrors, setFieldErrors] = useState<Record<string, string>>({});
  const [submitting, setSubmitting] = useState(false);
  const [banner, setBanner] = useState<Banner>(null);
  const [tests, setTests] = useState<Record<number, TestState>>({});
  const [toDelete, setToDelete] = useState<Connection | null>(null);
  const [deleting, setDeleting] = useState(false);

  const load = useCallback(async () => {
    try {
      setConnections(await exchangesApi.listConnections());
      setLoadError(null);
    } catch (err) {
      setLoadError(parseApiError(err).message);
    }
  }, []);

  useEffect(() => {
    void load();
  }, [load]);

  const set = (key: keyof ConnectionForm, value: string) => {
    setForm((f) => ({ ...f, [key]: value }));
    setFieldErrors((e) => {
      const next = { ...e };
      delete next[key];
      return next;
    });
  };

  const submit = async (e: React.FormEvent) => {
    e.preventDefault();
    const errors = validateConnectionForm(form);
    setFieldErrors(errors);
    if (Object.keys(errors).length) return;
    setSubmitting(true);
    setBanner(null);
    try {
      await exchangesApi.createConnection(toConnectionPayload(form));
      setForm({ ...EMPTY_CONNECTION_FORM, exchange: form.exchange }); // les secrets ne restent jamais en mémoire
      setBanner({ type: "success", text: "Connexion ajoutée. Utilise « Tester » pour vérifier tes soldes." });
      await load();
    } catch (err) {
      const problem = parseApiError(err);
      const mapped: Record<string, string> = {};
      for (const [field, messages] of Object.entries(problem.fields)) mapped[field] = messages[0];
      setFieldErrors(mapped);
      setBanner({ type: "error", text: problem.message });
    } finally {
      setSubmitting(false);
    }
  };

  const runTest = async (c: Connection) => {
    setTests((t) => ({ ...t, [c.id]: { loading: true } }));
    try {
      const result = await exchangesApi.testConnection(c.id);
      setTests((t) => ({ ...t, [c.id]: { loading: false, result } }));
    } catch (err) {
      const problem = parseApiError(err);
      setTests((t) => ({ ...t, [c.id]: { loading: false, error: problem.fields.detail?.[0] ?? problem.message } }));
    }
  };

  const confirmDelete = async () => {
    if (!toDelete) return;
    setDeleting(true);
    try {
      await exchangesApi.deleteConnection(toDelete.id);
      setBanner({ type: "success", text: "Connexion supprimée." });
      setToDelete(null);
      await load();
    } catch (err) {
      setBanner({ type: "error", text: parseApiError(err).message });
      setToDelete(null);
    } finally {
      setDeleting(false);
    }
  };

  return (
    <div className="bg-gray-50 min-h-screen font-body text-dark flex flex-col">
      <Navbar />
      <main className="flex-grow pt-24 pb-10 px-4 sm:px-6">
        <div className="max-w-5xl mx-auto space-y-6">
          <div className="flex items-center justify-between gap-3 flex-wrap">
            <div className="flex items-center gap-3">
              <div className="p-3 bg-white rounded-lg shadow-sm border border-gray-100">
                <KeyRound className="w-6 h-6 text-gold" />
              </div>
              <div>
                <h1 className="text-3xl font-heading font-bold text-primary">Connexions exchange</h1>
                <p className="text-gray-500 text-sm">Clés API utilisées par tes stratégies en mode live.</p>
              </div>
            </div>
            <Link to="/strategies" className="inline-flex items-center gap-2 text-sm font-bold text-primary hover:underline">
              <ArrowLeft className="w-4 h-4" /> Mes stratégies
            </Link>
          </div>

          <div className="flex items-start gap-3 bg-blue-50 border border-blue-200 rounded-xl p-4 text-sm text-blue-900">
            <ShieldCheck className="w-5 h-5 mt-0.5 shrink-0" />
            <div className="space-y-1">
              <p className="font-bold">Avant d'ajouter une clé</p>
              <ul className="list-disc pl-5 space-y-0.5">
                <li>Crée sur ton exchange une clé avec <strong>uniquement le droit « trading au comptant »</strong>.</li>
                <li><strong>Désactive le retrait</strong> et, si possible, limite la clé à l'adresse IP de ton serveur.</li>
                <li>Le secret est chiffré côté serveur et <strong>n'est jamais ré-affiché</strong>. Les clés sont vérifiées auprès de l'exchange avant d'être enregistrées.</li>
                <li>Le mode <strong>test (papier)</strong> n'envoie aucun ordre et n'a pas besoin de clé.</li>
              </ul>
            </div>
          </div>

          {banner && (
            <div
              role={banner.type === "error" ? "alert" : "status"}
              className={`flex items-start gap-2 rounded-lg border p-3 text-sm ${
                banner.type === "error" ? "bg-red-50 border-red-200 text-red-700" : "bg-green-50 border-green-200 text-green-700"
              }`}
            >
              {banner.type === "error" ? <AlertTriangle className="w-4 h-4 mt-0.5 shrink-0" /> : <CheckCircle className="w-4 h-4 mt-0.5 shrink-0" />}
              <span>{banner.text}</span>
            </div>
          )}

          {/* ---------------- formulaire ---------------- */}
          <form onSubmit={submit} noValidate aria-label="Ajouter une connexion" className="bg-white rounded-xl shadow-md border border-gray-100 p-4 md:p-6 space-y-4">
            <h2 className="font-heading font-bold text-primary">Ajouter une connexion</h2>
            <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
              <div>
                <label htmlFor="c-exchange" className="block text-sm font-bold mb-1">Exchange</label>
                <select id="c-exchange" value={form.exchange} disabled={submitting} onChange={(e) => set("exchange", e.target.value)} className={`${input} border-gray-300`}>
                  {EXCHANGES.map((x) => <option key={x.id} value={x.id}>{x.label}</option>)}
                </select>
              </div>
              <div>
                <label htmlFor="c-label" className="block text-sm font-bold mb-1">Nom (facultatif)</label>
                <input id="c-label" value={form.label} disabled={submitting} placeholder="ex : principal" autoComplete="off"
                  onChange={(e) => set("label", e.target.value)} className={`${input} ${fieldErrors.label ? "border-red-400 bg-red-50" : "border-gray-300"}`} />
                {fieldErrors.label && <p role="alert" className="text-xs text-red-600 mt-1">{fieldErrors.label}</p>}
              </div>
              <div>
                <label htmlFor="c-key" className="block text-sm font-bold mb-1">Clé API</label>
                <input id="c-key" value={form.api_key} disabled={submitting} autoComplete="off" spellCheck={false}
                  onChange={(e) => set("api_key", e.target.value)} className={`${input} font-mono ${fieldErrors.api_key ? "border-red-400 bg-red-50" : "border-gray-300"}`} />
                {fieldErrors.api_key && <p role="alert" className="text-xs text-red-600 mt-1">{fieldErrors.api_key}</p>}
              </div>
              <div>
                <label htmlFor="c-secret" className="block text-sm font-bold mb-1">Secret API</label>
                <input id="c-secret" type="password" value={form.api_secret} disabled={submitting} autoComplete="new-password"
                  onChange={(e) => set("api_secret", e.target.value)} className={`${input} font-mono ${fieldErrors.api_secret ? "border-red-400 bg-red-50" : "border-gray-300"}`} />
                {fieldErrors.api_secret && <p role="alert" className="text-xs text-red-600 mt-1">{fieldErrors.api_secret}</p>}
              </div>
              {form.exchange === "okx" && (
                <div className="md:col-span-2">
                  <label htmlFor="c-pass" className="block text-sm font-bold mb-1">Passphrase (OKX)</label>
                  <input id="c-pass" type="password" value={form.api_passphrase} disabled={submitting} autoComplete="new-password"
                    onChange={(e) => set("api_passphrase", e.target.value)} className={`${input} ${fieldErrors.api_passphrase ? "border-red-400 bg-red-50" : "border-gray-300"}`} />
                  {fieldErrors.api_passphrase && <p role="alert" className="text-xs text-red-600 mt-1">{fieldErrors.api_passphrase}</p>}
                </div>
              )}
            </div>
            <button type="submit" disabled={submitting} className="inline-flex items-center gap-2 px-5 py-2 rounded-lg bg-gold hover:bg-gold-hover text-white font-bold text-sm disabled:opacity-50">
              {submitting && <Loader2 className="w-4 h-4 animate-spin" />} {submitting ? "Vérification des clés…" : "Vérifier et ajouter"}
            </button>
          </form>

          {/* ---------------- liste ---------------- */}
          <section aria-label="Connexions enregistrées" className="space-y-3">
            <h2 className="font-heading font-bold text-primary">Mes connexions</h2>
            {loadError && <p role="alert" className="text-sm text-red-600">{loadError}</p>}
            {!loadError && connections === null && (
              <p role="status" className="flex items-center gap-2 text-sm text-gray-500"><Loader2 className="w-4 h-4 animate-spin" /> Chargement…</p>
            )}
            {connections && connections.length === 0 && (
              <div className="bg-white rounded-xl border border-gray-100 p-8 text-center text-sm text-gray-400">Aucune connexion pour le moment.</div>
            )}
            {connections?.map((c) => {
              const t = tests[c.id];
              return (
                <article key={c.id} aria-label={`Connexion ${c.label || c.exchange}`} className="bg-white rounded-xl shadow-sm border border-gray-100 p-4 space-y-3">
                  <div className="flex items-start justify-between gap-3 flex-wrap">
                    <div>
                      <p className="font-bold text-primary">
                        {c.label || "(sans nom)"} <span className="ml-2 text-xs uppercase text-gray-500">{c.exchange}</span>
                      </p>
                      <p className="text-xs text-gray-500 font-mono mt-0.5">{c.api_key_masked}</p>
                      <p className="text-xs text-gray-400 mt-1">
                        Ajoutée le {fmtDate(c.created_at)} · {c.is_active ? "active" : "désactivée"} ·{" "}
                        {c.strategy_count > 0 ? `utilisée par ${c.strategy_count} stratégie(s)` : "non utilisée"}
                      </p>
                    </div>
                    <div className="flex gap-2">
                      <button type="button" onClick={() => runTest(c)} disabled={t?.loading}
                        className="px-3 py-1.5 rounded-lg border border-gray-300 text-sm font-bold text-gray-700 hover:bg-gray-50 disabled:opacity-50">
                        {t?.loading ? "Test…" : "Tester"}
                      </button>
                      <button type="button" onClick={() => setToDelete(c)} disabled={c.strategy_count > 0}
                        title={c.strategy_count > 0 ? "Supprime d'abord les stratégies qui l'utilisent" : "Supprimer"}
                        aria-label={`Supprimer ${c.label || c.exchange}`}
                        className="px-3 py-1.5 rounded-lg border border-red-300 text-red-600 hover:bg-red-50 disabled:opacity-40">
                        <Trash2 className="w-4 h-4" />
                      </button>
                    </div>
                  </div>
                  {t?.error && <p role="alert" className="text-sm text-red-600">{t.error}</p>}
                  {t?.result && (
                    <div role="status" className="text-sm bg-green-50 border border-green-200 rounded-lg p-3">
                      <p className="font-bold text-green-700 mb-1">Connexion valide — soldes :</p>
                      {Object.keys(t.result.balances).length === 0 ? (
                        <p className="text-gray-500">Aucun solde positif.</p>
                      ) : (
                        <ul className="grid grid-cols-2 sm:grid-cols-4 gap-1 font-mono text-xs">
                          {Object.entries(t.result.balances).map(([coin, amount]) => <li key={coin}>{coin} : {amount}</li>)}
                        </ul>
                      )}
                    </div>
                  )}
                </article>
              );
            })}
          </section>
        </div>
      </main>
      <Footer />

      {toDelete && (
        <ConfirmModal title="Supprimer la connexion" confirmLabel="Supprimer" busy={deleting} onConfirm={confirmDelete} onCancel={() => setToDelete(null)}>
          <p>
            La connexion <strong>{toDelete.label || toDelete.exchange}</strong> ({toDelete.exchange}) sera supprimée avec ses clés chiffrées.
            Tu devras ressaisir les clés pour la recréer.
          </p>
        </ConfirmModal>
      )}
    </div>
  );
};

export default Connections;
