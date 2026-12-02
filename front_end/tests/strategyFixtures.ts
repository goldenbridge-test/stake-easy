import type { Asset, Connection, PositionRow, Strategy } from "../src/components/strategies/strategyTypes";

let n = 100;
export const strategy = (over: Partial<Strategy> = {}): Strategy => ({
  id: ++n, exchange: "binance", symbol: "BTC/USDT", mode: "test", balance_quote: "1000.00", discount_pct: "75.00",
  is_active: false, exchange_connection: null, symbol_base: "BTC", is_running: false, position_count: 0,
  connection_label: null, connection_active: null, open_positions: 0, closed_positions: 0, last_trade_at: null,
  created_at: "2025-06-01T10:00:00Z", ...over,
});

export const connection = (over: Partial<Connection> = {}): Connection => ({
  id: ++n, exchange: "binance", label: "principal", api_key_masked: "AKIA...3456", is_active: true,
  created_at: "2025-06-01T10:00:00Z", strategy_count: 0, ...over,
});

export const asset = (symbol: string, days = 900): Asset => ({
  symbol, base: symbol.split("/")[0], quote: symbol.split("/")[1], history_days: days, has_sufficient_history: days >= 365,
});

export const position = (over: Partial<PositionRow> = {}): PositionRow => ({
  id: ++n, strategy_config: 1, symbol: "BTC/USDT", mode: "test", entry_price: "100.0000", total_amount_base: "0.5000",
  total_quote_spent: "50.00", is_fully_closed: false, first_buy_at: "2025-06-02T10:00:00Z", total_pnl: 3.5, ...over,
});

export const appliedStrategy = (over: Partial<import("../src/components/strategies/strategyTypes").AppliedStrategy> = {}): import("../src/components/strategies/strategyTypes").AppliedStrategy => ({
  id: ++n, user: 1, template: 1, template_name: "Crypto 60/40", mode: "test", exchange_connection: null,
  allocated_amount: "1000.00", is_active: false,
  assets: [{ exchange: "binance", symbol: "BTC/USDT", allocation_pct: "60" }, { exchange: "binance", symbol: "ETH/USDT", allocation_pct: "40" }],
  total_allocation_pct: "100.00",
  per_asset_amounts: [{ exchange: "binance", symbol: "BTC/USDT", allocation_pct: "60", amount: "600.00" },
                      { exchange: "binance", symbol: "ETH/USDT", allocation_pct: "40", amount: "400.00" }],
  connector_required: false, runtime: [], created_at: "2025-06-01T10:00:00Z", updated_at: "2025-06-01T10:00:00Z", ...over,
});

export const strategyTemplate = (over: Partial<import("../src/components/strategies/strategyTypes").StrategyTemplate> = {}): import("../src/components/strategies/strategyTypes").StrategyTemplate => ({
  id: ++n, name: "Crypto 60/40", slug: "crypto-60-40", description: "", is_active: true,
  assets: [{ exchange: "binance", symbol: "BTC/USDT", allocation_pct: "60" }, { exchange: "binance", symbol: "ETH/USDT", allocation_pct: "40" }],
  total_allocation_pct: "100.00", created_by: null, created_at: "2025-06-01T10:00:00Z", updated_at: "2025-06-01T10:00:00Z", ...over,
});
