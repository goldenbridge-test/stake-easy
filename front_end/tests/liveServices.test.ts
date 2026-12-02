import { beforeEach, describe, expect, it, vi } from "vitest";
import api from "../src/services/api";
import { exchangesApi } from "../src/services/exchanges";
import { appliedApi, strategiesApi, templatesApi } from "../src/services/strategies";

vi.mock("../src/services/api", () => ({ default: { get: vi.fn(), post: vi.fn(), patch: vi.fn(), delete: vi.fn() } }));
const m = vi.mocked(api);

beforeEach(() => {
  vi.resetAllMocks();
  m.get.mockResolvedValue({ data: [] });
  m.post.mockResolvedValue({ data: "P" });
  m.patch.mockResolvedValue({ data: "U" });
  m.delete.mockResolvedValue({ data: undefined });
});

// Ces URL doivent rester identiques aux routes Django : /api/exchanges/... , /api/strategy/... , /api/execution/...
describe("exchangesApi", () => {
  it("connexions", async () => {
    await exchangesApi.listConnections();
    expect(m.get).toHaveBeenLastCalledWith("/exchanges/connections/");
    const input = { exchange: "binance", label: "x", api_key: "k", api_secret: "s" };
    expect(await exchangesApi.createConnection(input)).toBe("P");
    expect(m.post).toHaveBeenLastCalledWith("/exchanges/connections/", input);
    await exchangesApi.testConnection(7);
    expect(m.post).toHaveBeenLastCalledWith("/exchanges/connections/7/test/");
    await exchangesApi.deleteConnection(7);
    expect(m.delete).toHaveBeenLastCalledWith("/exchanges/connections/7/");
  });
  it("actifs : paramètre exchange", async () => {
    await exchangesApi.listAssets("bybit");
    expect(m.get).toHaveBeenLastCalledWith("/exchanges/assets/", { params: { exchange: "bybit" } });
  });
  it("accepte une liste simple ou paginée", async () => {
    m.get.mockResolvedValueOnce({ data: [{ id: 1 }] });
    expect(await exchangesApi.listConnections()).toEqual([{ id: 1 }]);
    m.get.mockResolvedValueOnce({ data: { results: [{ id: 2 }] } });
    expect(await exchangesApi.listConnections()).toEqual([{ id: 2 }]);
  });
});

describe("strategiesApi (runtime : lecture + start/stop + positions)", () => {
  it("list", async () => {
    await strategiesApi.list();
    expect(m.get).toHaveBeenLastCalledWith("/strategy/strategies/");
  });
  it("start : corps vide en papier, {confirm_live: true} en live", async () => {
    await strategiesApi.start(5);
    expect(m.post).toHaveBeenLastCalledWith("/strategy/strategies/5/start/", {});
    await strategiesApi.start(5, true);
    expect(m.post).toHaveBeenLastCalledWith("/strategy/strategies/5/start/", { confirm_live: true });
  });
  it("stop et positions", async () => {
    await strategiesApi.stop(5);
    expect(m.post).toHaveBeenLastCalledWith("/strategy/strategies/5/stop/");
    await strategiesApi.positions();
    expect(m.get).toHaveBeenLastCalledWith("/execution/positions/");
  });
});

// Concept v1.1 : user ne crée/édite pas ; admin crée template ; user applique + règle son capital.
describe("templatesApi (admin)", () => {
  it("list/get + CRUD admin", async () => {
    await templatesApi.list();
    expect(m.get).toHaveBeenLastCalledWith("/strategy/templates/");
    await templatesApi.get(3);
    expect(m.get).toHaveBeenLastCalledWith("/strategy/templates/3/");
    const input = { name: "Crypto 60/40", slug: "crypto-60-40",
      assets: [{ exchange: "binance", symbol: "BTC/USDT", allocation_pct: "60" }, { exchange: "binance", symbol: "ETH/USDT", allocation_pct: "40" }] };
    await templatesApi.create(input);
    expect(m.post).toHaveBeenLastCalledWith("/strategy/templates/", input);
    await templatesApi.update(3, { is_active: false });
    expect(m.patch).toHaveBeenLastCalledWith("/strategy/templates/3/", { is_active: false });
    await templatesApi.remove(3);
    expect(m.delete).toHaveBeenLastCalledWith("/strategy/templates/3/");
  });
});

describe("appliedApi (user applique + capital + start/stop)", () => {
  it("list + apply", async () => {
    await appliedApi.list();
    expect(m.get).toHaveBeenLastCalledWith("/strategy/applied/");
    const input = { template: 5, mode: "test" as const, exchange_connection: null, allocated_amount: "1000" };
    await appliedApi.apply(input);
    expect(m.post).toHaveBeenLastCalledWith("/strategy/applied/", input);
  });
  it("set-amount : réserver plus / retirer capital", async () => {
    await appliedApi.setAmount(5, "1500");
    expect(m.post).toHaveBeenLastCalledWith("/strategy/applied/5/set-amount/", { allocated_amount: "1500" });
  });
  it("start (live confirm) / stop / remove", async () => {
    await appliedApi.start(5); expect(m.post).toHaveBeenLastCalledWith("/strategy/applied/5/start/", {});
    await appliedApi.start(5, true); expect(m.post).toHaveBeenLastCalledWith("/strategy/applied/5/start/", { confirm_live: true });
    await appliedApi.stop(5); expect(m.post).toHaveBeenLastCalledWith("/strategy/applied/5/stop/");
    await appliedApi.remove(5); expect(m.delete).toHaveBeenLastCalledWith("/strategy/applied/5/");
  });
});
