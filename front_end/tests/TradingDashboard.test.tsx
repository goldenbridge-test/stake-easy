import { render, screen } from "@testing-library/react";
import { MemoryRouter } from "react-router-dom";
import { beforeEach, describe, expect, it, vi } from "vitest";
import TradingDashboard from "../src/components/TradingDashboard";
import api from "../src/services/api";

vi.mock("../src/services/api", () => ({ default: { get: vi.fn() } }));
const get = vi.mocked(api.get);

const performance = {
  realized_pnl: 118.29, realized_pnl_pct: 18.4, open_positions: 81, closed_positions: 15, win_rate_pct: 100,
  total_buys: 175, total_sells: 561, max_drawdown_pct: 7.5, sharpe_ratio: 1.2,
};
const positions = [
  { id: 1, symbol: "SOL/USDT", mode: "walkforward", entry_price: "225.2000", total_amount_base: "0.0178", total_quote_spent: "4.00", unrealized_pnl: 3.7 },
  { id: 2, symbol: "ADA/USDT", mode: "test", entry_price: "0.5000", total_amount_base: "8.0000", total_quote_spent: "4.00", unrealized_pnl: -0.2 },
];

beforeEach(() => {
  vi.resetAllMocks();
  get.mockImplementation(async (url: string) => ({ data: url.includes("performance") ? performance : positions }));
});

describe("tableau de bord /arima", () => {
  it("la colonne « Actif » affiche le symbole renvoyé par l'API", async () => {
    render(<MemoryRouter><TradingDashboard /></MemoryRouter>);
    expect(await screen.findByText("SOL/USDT")).toBeInTheDocument();
    expect(screen.getByText("ADA/USDT")).toBeInTheDocument();
    expect(screen.getByText("walkforward")).toBeInTheDocument();
    expect(screen.getByText("test")).toBeInTheDocument();
  });

  it("liens vers les pages Stratégies et Connexions, boutons d'origine conservés", async () => {
    render(<MemoryRouter><TradingDashboard /></MemoryRouter>);
    await screen.findByText("SOL/USDT");
    expect(screen.getByRole("link", { name: /Stratégies/ })).toHaveAttribute("href", "/strategies");
    expect(screen.getByRole("link", { name: /Connexions/ })).toHaveAttribute("href", "/connections");
    expect(screen.getByRole("link", { name: /Backtest/ })).toHaveAttribute("href", "/arima/backtest");
    expect(screen.getByRole("link", { name: /Portfolio/ })).toHaveAttribute("href", "/arima/portfolio");
    expect(screen.getByRole("link", { name: /Charts/ })).toBeInTheDocument();
  });

  it("les indicateurs de performance s'affichent", async () => {
    render(<MemoryRouter><TradingDashboard /></MemoryRouter>);
    expect(await screen.findByText("118.29 USDT")).toBeInTheDocument();
    expect(screen.getByText("81")).toBeInTheDocument();
    expect(screen.getByText("7.5%", { exact: false })).toBeInTheDocument();
  });
});
