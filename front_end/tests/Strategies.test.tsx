import { render, screen, waitFor, within } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { MemoryRouter } from "react-router-dom";
import { beforeEach, describe, expect, it, vi } from "vitest";
import Strategies from "../src/components/Strategies";
import { exchangesApi } from "../src/services/exchanges";
import { appliedApi, strategiesApi, templatesApi } from "../src/services/strategies";
import { appliedStrategy, connection, position, strategyTemplate } from "./strategyFixtures";

vi.mock("../src/services/exchanges", () => ({ exchangesApi: { listConnections: vi.fn(), listAssets: vi.fn() } }));
vi.mock("../src/services/strategies", () => ({
  appliedApi: { list: vi.fn(), apply: vi.fn(), start: vi.fn(), stop: vi.fn(), setAmount: vi.fn(), remove: vi.fn() },
  templatesApi: { list: vi.fn(), create: vi.fn(), update: vi.fn(), remove: vi.fn() },
  strategiesApi: { positions: vi.fn() },
}));
const ex = vi.mocked(exchangesApi);
const applied = vi.mocked(appliedApi);
const tpl = vi.mocked(templatesApi);
const pos = vi.mocked(strategiesApi.positions);

const conn = connection({ id: 7, label: "principal" });
const TPL = strategyTemplate({ id: 5, name: "Crypto 60/40" });

async function open(list = [appliedStrategy({ id: 1, template_name: "Crypto 60/40" })], templates = [TPL]) {
  applied.list.mockResolvedValue(list);
  tpl.list.mockResolvedValue(templates);
  const user = userEvent.setup();
  render(<MemoryRouter><Strategies /></MemoryRouter>);
  await screen.findByRole("heading", { name: "Mes stratégies" });
  if (list.length) await screen.findByLabelText(/^Stratégie Crypto 60\/40/);
  return user;
}

beforeEach(() => {
  vi.resetAllMocks();
  ex.listConnections.mockResolvedValue([conn]);
  pos.mockResolvedValue([]);
});

describe("concept v1.1 : appliquer une stratégie prête, régler son capital, rien d'autre", () => {
  it("liste les stratégies appliquées, actifs + allocation + capital", async () => {
    await open([appliedStrategy({ id: 1, template_name: "Crypto 60/40", allocated_amount: "2000" })]);
    expect(screen.getByLabelText(/^Stratégie Crypto 60\/40/)).toBeInTheDocument();
    expect(screen.getByText(/BTC\/USDT.*60%/)).toBeInTheDocument();
    expect(screen.getByText(/ETH\/USDT.*40%/)).toBeInTheDocument();
    expect(screen.getByText(/Capital réservé 2/)).toBeInTheDocument();
  });

  it("message concept : stratégie créée par admin, reliquat reste, test sans ordre", async () => {
    await open();
    expect(screen.getByText(/créée par un admin/i)).toBeInTheDocument();
    expect(screen.getByText(/reliquat reste sur ton compte/i)).toBeInTheDocument();
  });

  it("appliquer une stratégie : choisir template + montant, PAS d'édition d'actifs", async () => {
    applied.apply.mockResolvedValue(appliedStrategy());
    const user = await open([]);
    await user.click(screen.getByRole("button", { name: /Appliquer une stratégie/ }));
    const d = await screen.findByRole("dialog");
    expect(within(d).getByLabelText("Stratégie")).toBeInTheDocument();
    expect(within(d).getByLabelText(/Montant réservé/)).toBeInTheDocument();
    expect(within(d).queryByLabelText(/Actif/)).not.toBeInTheDocument();
    await user.clear(within(d).getByLabelText(/Montant réservé/));
    await user.type(within(d).getByLabelText(/Montant réservé/), "500");
    await user.click(within(d).getByRole("button", { name: "Appliquer" }));
    await waitFor(() => expect(applied.apply).toHaveBeenCalledTimes(1));
    expect(applied.apply).toHaveBeenCalledWith({ template: TPL.id, mode: "test", exchange_connection: null, allocated_amount: "500" });
  });

  it("aperçu répartition par actif dans la modale", async () => {
    const user = await open([]);
    await user.click(screen.getByRole("button", { name: /Appliquer une stratégie/ }));
    const d = await screen.findByRole("dialog");
    await user.clear(within(d).getByLabelText(/Montant réservé/)); await user.type(within(d).getByLabelText(/Montant réservé/), "1000");
    expect(within(d).getByText(/Répartition/)).toBeInTheDocument();
  });

  it("live exige une connexion active", async () => {
    applied.apply.mockResolvedValue(appliedStrategy());
    const user = await open([], [TPL]);
    await user.click(screen.getByRole("button", { name: /Appliquer une stratégie/ }));
    const d = await screen.findByRole("dialog");
    await user.click(within(d).getByLabelText(/^Live/));
    await user.click(within(d).getByRole("button", { name: "Appliquer" }));
    expect(applied.apply).not.toHaveBeenCalled();
    expect(within(d).getByText(/connexion exchange active est requise en live/i)).toBeInTheDocument();
  });

  it("régler son capital : réserver plus / retirer, rien d'autre", async () => {
    applied.setAmount.mockResolvedValue(appliedStrategy());
    const user = await open([appliedStrategy({ id: 3, allocated_amount: "1000" })]);
    await user.click(screen.getByRole("button", { name: /Capital Crypto 60\/40/ }));
    const d = await screen.findByRole("dialog");
    const input = within(d).getByLabelText("Montant réservé");
    await user.clear(input); await user.type(input, "1500");
    await user.click(within(d).getByRole("button", { name: "Enregistrer" }));
    await waitFor(() => expect(applied.setAmount).toHaveBeenCalledWith(3, "1500"));
  });

  it("aucune édition de la stratégie prête (pas de Modifier actifs / créer template user)", async () => {
    await open();
    expect(screen.queryByRole("button", { name: /Modifier/ })).not.toBeInTheDocument();
    expect(screen.queryByRole("button", { name: /Nouvelle stratégie/ })).not.toBeInTheDocument();
  });

  it("démarrer (test sans confirm)", async () => {
    applied.start.mockResolvedValue({ status: "started", id: 1 });
    const user = await open([appliedStrategy({ id: 1, is_active: false })]);
    await user.click(screen.getByRole("button", { name: /Démarrer/ }));
    await waitFor(() => expect(applied.start).toHaveBeenCalledWith(1, false));
  });

  it("live démarré avec confirmation", async () => {
    applied.start.mockResolvedValue({ status: "started", id: 2 });
    const user = await open([appliedStrategy({ id: 2, mode: "live", exchange_connection: 7, connector_required: true, is_active: false })]);
    await user.click(screen.getByRole("button", { name: /Démarrer/ }));
    await waitFor(() => expect(applied.start).toHaveBeenCalledWith(2, true));
  });

  it("retirer une stratégie appliquée (arrêtée)", async () => {
    applied.remove.mockResolvedValue();
    const user = await open([appliedStrategy({ id: 4, is_active: false })]);
    await user.click(screen.getByRole("button", { name: /Retirer Crypto 60\/40/ }));
    await user.click(within(await screen.findByRole("dialog")).getByRole("button", { name: "Retirer" }));
    await waitFor(() => expect(applied.remove).toHaveBeenCalledWith(4));
  });

  it("positions par runtime", async () => {
    pos.mockResolvedValue([position({ strategy_config: 11, is_fully_closed: false })]);
    await open([appliedStrategy({ runtime: [{ id: 11, exchange: "binance", symbol: "BTC/USDT", balance_quote: "600", is_active: true }] })]);
    expect(screen.getByText(/1 ouvertes/)).toBeInTheDocument();
  });
});
