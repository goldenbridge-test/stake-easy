import { describe, expect, it } from "vitest";
import { axiosError } from "./helpers";
import { parseApiError } from "../src/components/strategies/apiError";
import {
  EMPTY_CONNECTION_FORM, EMPTY_STRATEGY_FORM, balanceWarning, connectionLabel, countByFilter, filterStrategies,
  fmtAmount, toConnectionPayload, toStrategyPayload, validateConnectionForm, validateStrategyForm,
} from "../src/components/strategies/strategyLogic";
import { connection, strategy } from "./strategyFixtures";

const list = [strategy({ mode: "test" }), strategy({ mode: "live" }), strategy({ mode: "live" }), strategy({ mode: "walkforward" })];

describe("filtres par mode", () => {
  it("la vue par défaut (active) masque les backtests", () => {
    expect(filterStrategies(list, "active").map((s) => s.mode)).toEqual(["test", "live", "live"]);
    expect(filterStrategies(list, "walkforward")).toHaveLength(1);
    expect(filterStrategies(list, "live")).toHaveLength(2);
    expect(filterStrategies(list, "all")).toHaveLength(4);
  });
  it("compteurs", () => {
    expect(countByFilter(list)).toEqual({ all: 4, active: 3, test: 1, live: 2, walkforward: 1 });
    expect(countByFilter([])).toEqual({ all: 0, active: 0, test: 0, live: 0, walkforward: 0 });
  });
});

describe("validateStrategyForm", () => {
  const ok = { ...EMPTY_STRATEGY_FORM, symbol: "BTC/USDT" };
  it("formulaire valide", () => expect(validateStrategyForm(ok)).toEqual({}));
  it("actif requis (sauf en édition)", () => {
    expect(validateStrategyForm(EMPTY_STRATEGY_FORM).symbol).toBeDefined();
    expect(validateStrategyForm(EMPTY_STRATEGY_FORM, true).symbol).toBeUndefined();
  });
  it.each(["", "0", "-5", "abc", "1e3", "12.345", "1000000000001"])("capital invalide : %j", (value) => {
    expect(validateStrategyForm({ ...ok, balance_quote: value }).balance_quote).toBeDefined();
  });
  it.each(["1000", "0,5", "250.75"])("capital valide : %j", (value) => {
    expect(validateStrategyForm({ ...ok, balance_quote: value }).balance_quote).toBeUndefined();
  });
  it.each(["", "-1", "100.5", "abc", "50.123"])("discount invalide : %j", (value) => {
    expect(validateStrategyForm({ ...ok, discount_pct: value }).discount_pct).toBeDefined();
  });
  it.each(["0", "75", "100", "62,5"])("discount valide : %j", (value) => {
    expect(validateStrategyForm({ ...ok, discount_pct: value }).discount_pct).toBeUndefined();
  });
  it("live : connexion requise ; test : facultative", () => {
    expect(validateStrategyForm({ ...ok, mode: "live" }).exchange_connection).toBeDefined();
    expect(validateStrategyForm({ ...ok, mode: "live", exchange_connection: "7" }).exchange_connection).toBeUndefined();
    expect(validateStrategyForm({ ...ok, mode: "test" }).exchange_connection).toBeUndefined();
  });
});

describe("toStrategyPayload", () => {
  const base = { ...EMPTY_STRATEGY_FORM, symbol: "BTC/USDT", balance_quote: "1000,50", discount_pct: "62,5" };
  it("test : montants normalisés, connexion nulle, is_active = choix de l'utilisateur", () => {
    expect(toStrategyPayload(base)).toEqual({
      exchange: "binance", symbol: "BTC/USDT", mode: "test", balance_quote: "1000.5", discount_pct: "62.5",
      exchange_connection: null, is_active: true,
    });
    expect(toStrategyPayload({ ...base, start_now: false }).is_active).toBe(false);
  });
  it("live : is_active n'est JAMAIS envoyé (le serveur impose « arrêtée »)", () => {
    const payload = toStrategyPayload({ ...base, mode: "live", exchange_connection: "7", start_now: true });
    expect(payload).not.toHaveProperty("is_active");
    expect(payload.exchange_connection).toBe(7);
  });
});

describe("connexion : validation et charge utile", () => {
  it("clé et secret requis, passphrase requise pour OKX seulement", () => {
    expect(Object.keys(validateConnectionForm(EMPTY_CONNECTION_FORM))).toEqual(["api_key", "api_secret"]);
    expect(validateConnectionForm({ ...EMPTY_CONNECTION_FORM, api_key: "k", api_secret: "s" })).toEqual({});
    expect(validateConnectionForm({ ...EMPTY_CONNECTION_FORM, exchange: "okx", api_key: "k", api_secret: "s" }).api_passphrase).toBeDefined();
    expect(validateConnectionForm({ ...EMPTY_CONNECTION_FORM, api_key: "  ", api_secret: "s" }).api_key).toBeDefined();
  });
  it("retire les espaces de copier-coller, passphrase uniquement pour OKX", () => {
    const form = { exchange: "binance", label: " principal ", api_key: " KEY ", api_secret: " SEC\n", api_passphrase: "ignored" };
    expect(toConnectionPayload(form)).toEqual({ exchange: "binance", label: "principal", api_key: "KEY", api_secret: "SEC" });
    expect(toConnectionPayload({ ...form, exchange: "okx" }).api_passphrase).toBe("ignored");
  });
});

describe("balanceWarning", () => {
  it("aucun avertissement si le solde couvre le capital", () => expect(balanceWarning({ USDT: 5000 }, "BTC/USDT", "1000")).toBeNull());
  it("avertit si le solde est insuffisant ou si la monnaie est absente", () => {
    expect(balanceWarning({ USDT: 100 }, "BTC/USDT", "1000.00")).toMatch(/USDT.*100.*1000/);
    expect(balanceWarning({ BTC: 2 }, "BTC/USDT", "10")).toMatch(/Solde USDT.*: 0/);
  });
});

describe("divers", () => {
  it("libellés et montants", () => {
    expect(connectionLabel({ exchange: "binance", label: "principal" })).toBe("principal (binance)");
    expect(connectionLabel(connection({ label: "" }))).toBe("binance");
    expect(fmtAmount(null)).toBe("—");
    expect(fmtAmount("")).toBe("—");
    expect(fmtAmount("abc")).toBe("abc");
    expect(fmtAmount(1234.5)).toMatch(/1.234,5|1 234,5/);
  });
});

describe("parseApiError (format DRF)", () => {
  it("400 : erreurs par champ", () => {
    const p = parseApiError(axiosError(400, { symbol: ["Historique insuffisant."], balance_quote: "invalide" }));
    expect(p.fields).toEqual({ symbol: ["Historique insuffisant."], balance_quote: ["invalide"] });
    expect(p.message).toBe("Corrige les champs signalés.");
  });
  it("400 / 409 : detail", () => {
    expect(parseApiError(axiosError(400, { detail: "Confirmation requise." })).message).toBe("Confirmation requise.");
    expect(parseApiError(axiosError(409, { detail: "Arrête la stratégie avant de la supprimer." })).message).toMatch(/Arrête/);
    expect(parseApiError(axiosError(400, { non_field_errors: ["Incohérent."] })).message).toBe("Incohérent.");
  });
  it("codes génériques et réseau", () => {
    expect(parseApiError(axiosError(401, {})).message).toMatch(/expirée/);
    expect(parseApiError(axiosError(403, {})).message).toMatch(/refusé/);
    expect(parseApiError(axiosError(404, {})).message).toMatch(/Introuvable/);
    expect(parseApiError(axiosError(500, "<html>")).message).toMatch(/500/);
    expect(parseApiError(axiosError(undefined)).message).toBe("Serveur injoignable.");
    expect(parseApiError(new Error("x")).message).toBe("Erreur inattendue.");
  });
  it("une liste ou un corps vide ne casse pas l'analyse", () => {
    expect(parseApiError(axiosError(400, ["a"])).fields).toEqual({});
    expect(parseApiError(axiosError(400, undefined)).message).toBe("Erreur (400).");
  });
});
