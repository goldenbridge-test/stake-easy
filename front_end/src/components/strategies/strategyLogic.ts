// Logique pure (sans React) des pages Connexions et Stratégies.
import { normDecimal } from "../admin/arimaParamsLogic";
import type { Connection, ConnectionInput, Mode, Strategy } from "./strategyTypes";

export const EXCHANGES = [
  { id: "binance", label: "Binance" },
  { id: "bybit", label: "Bybit" },
  { id: "okx", label: "OKX" },
] as const;

export const MODE_LABEL: Record<Mode, string> = { test: "Test (papier)", live: "Live", walkforward: "Backtest" };
export const MODE_BADGE: Record<Mode, string> = {
  test: "bg-blue-50 text-blue-700 border-blue-200",
  live: "bg-red-50 text-red-700 border-red-200",
  walkforward: "bg-gray-100 text-gray-600 border-gray-200",
};

// ------------------------------------------------------------------ filtres
export type ModeFilter = "active" | "test" | "live" | "walkforward" | "all";

/** « active » (défaut) = test + live : les backtests (une stratégie « walkforward » par backtest lancé) sont masqués. */
export function filterStrategies(list: Strategy[], filter: ModeFilter): Strategy[] {
  switch (filter) {
    case "all": return list;
    case "active": return list.filter((s) => s.mode !== "walkforward");
    default: return list.filter((s) => s.mode === filter);
  }
}

export function countByFilter(list: Strategy[]): Record<ModeFilter, number> {
  return {
    all: list.length,
    active: filterStrategies(list, "active").length,
    test: filterStrategies(list, "test").length,
    live: filterStrategies(list, "live").length,
    walkforward: filterStrategies(list, "walkforward").length,
  };
}

// ------------------------------------------------------------------ formulaire de stratégie
export interface StrategyForm {
  mode: Mode;
  exchange: string;
  symbol: string;
  balance_quote: string;
  discount_pct: string;
  exchange_connection: string; // id en texte ("" = aucune)
  start_now: boolean;          // test seulement
}

export const EMPTY_STRATEGY_FORM: StrategyForm = {
  mode: "test", exchange: "binance", symbol: "", balance_quote: "1000", discount_pct: "75",
  exchange_connection: "", start_now: true,
};

export function validateStrategyForm(form: StrategyForm, editing = false): Record<string, string> {
  const errors: Record<string, string> = {};
  if (!editing && !form.symbol) errors.symbol = "Choisis un actif.";
  const capital = normDecimal(form.balance_quote);
  if (capital === null || Number(capital) <= 0) errors.balance_quote = "Un montant supérieur à 0 est attendu.";
  else if (Number(capital) > 1e12) errors.balance_quote = "Montant trop élevé.";
  else if ((capital.split(".")[1] ?? "").length > 2) errors.balance_quote = "Maximum 2 décimales.";
  const discount = normDecimal(form.discount_pct);
  if (discount === null || Number(discount) < 0 || Number(discount) > 100) errors.discount_pct = "Un pourcentage entre 0 et 100 est attendu.";
  else if ((discount.split(".")[1] ?? "").length > 2) errors.discount_pct = "Maximum 2 décimales.";
  if (form.mode === "live" && !form.exchange_connection) errors.exchange_connection = "Une connexion exchange est requise en live.";
  return errors;
}

/** Montants au format de l'API (chaînes décimales normalisées). */
export function toStrategyPayload(form: StrategyForm) {
  return {
    exchange: form.exchange,
    symbol: form.symbol,
    mode: form.mode,
    balance_quote: normDecimal(form.balance_quote) ?? form.balance_quote,
    discount_pct: normDecimal(form.discount_pct) ?? form.discount_pct,
    exchange_connection: form.exchange_connection ? Number(form.exchange_connection) : null,
    // live : jamais envoyé (le serveur force « arrêtée ») ; test : le choix de l'utilisateur
    ...(form.mode === "live" ? {} : { is_active: form.start_now }),
  };
}

// ------------------------------------------------------------------ connexion
export interface ConnectionForm { exchange: string; label: string; api_key: string; api_secret: string; api_passphrase: string }
export const EMPTY_CONNECTION_FORM: ConnectionForm = { exchange: "binance", label: "", api_key: "", api_secret: "", api_passphrase: "" };

export function validateConnectionForm(form: ConnectionForm): Record<string, string> {
  const errors: Record<string, string> = {};
  if (!form.api_key.trim()) errors.api_key = "La clé API est requise.";
  if (!form.api_secret.trim()) errors.api_secret = "Le secret API est requis.";
  if (form.exchange === "okx" && !form.api_passphrase.trim()) errors.api_passphrase = "Le passphrase est requis pour OKX.";
  return errors;
}

/** Les espaces autour d'une clé collée sont presque toujours une erreur de copier-coller : on les retire. */
export function toConnectionPayload(form: ConnectionForm): ConnectionInput {
  return {
    exchange: form.exchange,
    label: form.label.trim(),
    api_key: form.api_key.trim(),
    api_secret: form.api_secret.trim(),
    ...(form.exchange === "okx" ? { api_passphrase: form.api_passphrase.trim() } : {}),
  };
}

// ------------------------------------------------------------------ divers
export const quoteOf = (symbol: string) => symbol.split("/")[1] ?? "";

/** Avertissement si le solde de l'exchange (monnaie de cotation) est inférieur au capital configuré. */
export function balanceWarning(balances: Record<string, number>, symbol: string, capital: string): string | null {
  const quote = quoteOf(symbol);
  const free = balances[quote] ?? 0;
  const wanted = Number(normDecimal(capital) ?? capital);
  if (free >= wanted) return null;
  return `Solde ${quote} sur l'exchange : ${free} — inférieur au capital configuré (${wanted}). Des ordres pourraient être refusés.`;
}

export function connectionLabel(c: Pick<Connection, "exchange" | "label">): string {
  return c.label ? `${c.label} (${c.exchange})` : c.exchange;
}

export const fmtDate = (iso: string | null) => (iso ? new Date(iso).toLocaleString("fr-FR", { dateStyle: "short", timeStyle: "short" }) : "—");
export const fmtAmount = (value: string | number | null | undefined) => {
  if (value === null || value === undefined || value === "") return "—";
  const n = Number(value);
  return Number.isFinite(n) ? n.toLocaleString("fr-FR", { maximumFractionDigits: 4 }) : String(value);
};
