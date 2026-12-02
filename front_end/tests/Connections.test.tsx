import { render, screen, waitFor, within } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { MemoryRouter } from "react-router-dom";
import { beforeEach, describe, expect, it, vi } from "vitest";
import Connections from "../src/components/Connections";
import { exchangesApi } from "../src/services/exchanges";
import { axiosError } from "./helpers";
import { connection } from "./strategyFixtures";

vi.mock("../src/services/exchanges", () => ({
  exchangesApi: { listConnections: vi.fn(), createConnection: vi.fn(), testConnection: vi.fn(), deleteConnection: vi.fn(), listAssets: vi.fn() },
}));
const api = vi.mocked(exchangesApi);

const renderPage = async () => {
  const user = userEvent.setup();
  render(<MemoryRouter><Connections /></MemoryRouter>);
  await screen.findByRole("heading", { name: "Mes connexions" });
  return user;
};
const fill = async (user: ReturnType<typeof userEvent.setup>, key = "MYKEY123", secret = "MYSECRET456") => {
  await user.type(screen.getByLabelText("Clé API"), key);
  await user.type(screen.getByLabelText("Secret API"), secret);
};

beforeEach(() => {
  vi.resetAllMocks();
  api.listConnections.mockResolvedValue([]);
});

describe("affichage", () => {
  it("consigne de sécurité visible et état vide", async () => {
    await renderPage();
    expect(screen.getByText(/uniquement le droit « trading au comptant »/)).toBeInTheDocument();
    expect(screen.getByText(/Désactive le retrait/i)).toBeInTheDocument();
    expect(screen.getByText("Aucune connexion pour le moment.")).toBeInTheDocument();
  });

  it("le secret est un champ mot de passe", async () => {
    await renderPage();
    expect(screen.getByLabelText("Secret API")).toHaveAttribute("type", "password");
  });

  it("liste : clé masquée, jamais de secret, nombre de stratégies liées", async () => {
    api.listConnections.mockResolvedValue([connection({ label: "bot", strategy_count: 2 }), connection({ label: "libre", exchange: "bybit" })]);
    await renderPage();
    expect(screen.getAllByText("AKIA...3456")).toHaveLength(2);
    expect(screen.getByText(/utilisée par 2 stratégie\(s\)/)).toBeInTheDocument();
    expect(screen.getByText(/non utilisée/)).toBeInTheDocument();
  });

  it("erreur de chargement", async () => {
    api.listConnections.mockRejectedValue(axiosError(500, {}));
    render(<MemoryRouter><Connections /></MemoryRouter>);
    expect(await screen.findByText(/Erreur du serveur \(500\)/)).toBeInTheDocument();
  });
});

describe("ajout", () => {
  it("validation locale : rien n'est envoyé si la clé ou le secret manquent", async () => {
    const user = await renderPage();
    await user.click(screen.getByRole("button", { name: "Vérifier et ajouter" }));
    expect(screen.getByText("La clé API est requise.")).toBeInTheDocument();
    expect(screen.getByText("Le secret API est requis.")).toBeInTheDocument();
    expect(api.createConnection).not.toHaveBeenCalled();
  });

  it("envoie les valeurs nettoyées, puis VIDE les champs secrets et recharge la liste", async () => {
    api.createConnection.mockResolvedValue(connection());
    const user = await renderPage();
    await user.type(screen.getByLabelText("Nom (facultatif)"), " principal ");
    await fill(user, "  MYKEY123  ", "  MYSECRET456 ");
    await user.click(screen.getByRole("button", { name: "Vérifier et ajouter" }));
    await waitFor(() => expect(api.createConnection).toHaveBeenCalledTimes(1));
    expect(api.createConnection).toHaveBeenCalledWith({ exchange: "binance", label: "principal", api_key: "MYKEY123", api_secret: "MYSECRET456" });
    expect(await screen.findByText(/Connexion ajoutée/)).toBeInTheDocument();
    expect(screen.getByLabelText("Clé API")).toHaveValue("");
    expect(screen.getByLabelText("Secret API")).toHaveValue("");
    expect(api.listConnections).toHaveBeenCalledTimes(2);
  });

  it("OKX : le passphrase apparaît, est requis, et part dans la requête", async () => {
    api.createConnection.mockResolvedValue(connection({ exchange: "okx" }));
    const user = await renderPage();
    expect(screen.queryByLabelText(/Passphrase/)).not.toBeInTheDocument();
    await user.selectOptions(screen.getByLabelText("Exchange"), "okx");
    await fill(user);
    await user.click(screen.getByRole("button", { name: "Vérifier et ajouter" }));
    expect(screen.getByText("Le passphrase est requis pour OKX.")).toBeInTheDocument();
    await user.type(screen.getByLabelText(/Passphrase/), "pp");
    await user.click(screen.getByRole("button", { name: "Vérifier et ajouter" }));
    await waitFor(() => expect(api.createConnection).toHaveBeenCalledWith(expect.objectContaining({ exchange: "okx", api_passphrase: "pp" })));
  });

  it("clés refusées par l'exchange : message sous le champ, les saisies sont conservées", async () => {
    api.createConnection.mockRejectedValue(axiosError(400, { api_key: ["Clés refusées par l'exchange."] }));
    const user = await renderPage();
    await fill(user);
    await user.click(screen.getByRole("button", { name: "Vérifier et ajouter" }));
    expect(await screen.findByText("Clés refusées par l'exchange.", { selector: "p" })).toBeInTheDocument();
    expect(screen.getByLabelText("Clé API")).toHaveValue("MYKEY123");
  });

  it("doublon : message clair sous le nom", async () => {
    api.createConnection.mockRejectedValue(axiosError(400, { label: ["Tu as déjà une connexion avec ce nom sur cet exchange."] }));
    const user = await renderPage();
    await fill(user);
    await user.click(screen.getByRole("button", { name: "Vérifier et ajouter" }));
    expect(await screen.findByText(/déjà une connexion avec ce nom/, { selector: "p.text-xs" })).toBeInTheDocument();
  });
});

describe("test et suppression", () => {
  it("Tester : affiche les soldes", async () => {
    const c = connection();
    api.listConnections.mockResolvedValue([c]);
    api.testConnection.mockResolvedValue({ status: "ok", balances: { USDT: 120.5 } });
    const user = await renderPage();
    await user.click(screen.getByRole("button", { name: "Tester" }));
    expect(await screen.findByText(/Connexion valide/)).toBeInTheDocument();
    expect(screen.getByText("USDT : 120.5")).toBeInTheDocument();
    expect(api.testConnection).toHaveBeenCalledWith(c.id);
  });

  it("Tester : erreur de l'exchange", async () => {
    api.listConnections.mockResolvedValue([connection()]);
    api.testConnection.mockRejectedValue(axiosError(400, { status: "auth_error", detail: "Clés invalides ou expirées" }));
    const user = await renderPage();
    await user.click(screen.getByRole("button", { name: "Tester" }));
    expect(await screen.findByText("Clés invalides ou expirées")).toBeInTheDocument();
  });

  it("suppression impossible tant qu'une stratégie utilise la connexion", async () => {
    api.listConnections.mockResolvedValue([connection({ label: "bot", strategy_count: 1 })]);
    await renderPage();
    expect(screen.getByRole("button", { name: "Supprimer bot" })).toBeDisabled();
  });

  it("suppression : confirmation puis appel, liste rafraîchie", async () => {
    const c = connection({ label: "libre" });
    api.listConnections.mockResolvedValue([c]);
    api.deleteConnection.mockResolvedValue();
    const user = await renderPage();
    await user.click(screen.getByRole("button", { name: "Supprimer libre" }));
    const dialog = await screen.findByRole("dialog");
    expect(api.deleteConnection).not.toHaveBeenCalled();
    await user.click(within(dialog).getByRole("button", { name: "Supprimer" }));
    await waitFor(() => expect(api.deleteConnection).toHaveBeenCalledWith(c.id));
    expect(await screen.findByText("Connexion supprimée.")).toBeInTheDocument();
  });

  it("suppression refusée par le serveur (409) : message affiché", async () => {
    api.listConnections.mockResolvedValue([connection({ label: "libre" })]);
    api.deleteConnection.mockRejectedValue(axiosError(409, { detail: "Cette connexion est utilisée par 1 stratégie(s)." }));
    const user = await renderPage();
    await user.click(screen.getByRole("button", { name: "Supprimer libre" }));
    await user.click(within(await screen.findByRole("dialog")).getByRole("button", { name: "Supprimer" }));
    expect(await screen.findByText(/utilisée par 1 stratégie/, { selector: "span" })).toBeInTheDocument();
  });
});
