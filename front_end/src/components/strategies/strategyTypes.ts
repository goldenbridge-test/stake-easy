// Types des API « connexions exchange » et « stratégies » (backend : /api/exchanges/ et /api/strategy/).
export type Mode = "test" | "live" | "walkforward";
export type ExchangeId = "binance" | "bybit" | "okx";

export interface Strategy {
  id: number;
  exchange: string;
  symbol: string;
  mode: Mode;
  balance_quote: string;
  discount_pct: string;
  is_active: boolean;
  exchange_connection: number | null;
  symbol_base: string;
  is_running: boolean;
  position_count: number;
  connection_label: string | null;
  connection_active: boolean | null;
  open_positions: number;
  closed_positions: number;
  last_trade_at: string | null;
  created_at: string;
}

export interface StrategyInput {
  exchange: string;
  symbol: string;
  mode: Mode;
  balance_quote: string;
  discount_pct: string;
  exchange_connection: number | null;
  /** Omis pour le live : le serveur le force à false (activation uniquement via « start » confirmé). */
  is_active?: boolean;
}

export interface Connection {
  id: number;
  exchange: string;
  label: string;
  api_key_masked: string;
  is_active: boolean;
  created_at: string;
  strategy_count: number;
}

export interface ConnectionInput {
  exchange: string;
  label: string;
  api_key: string;
  api_secret: string;
  api_passphrase?: string;
}

export interface Asset {
  symbol: string;
  base: string;
  quote: string;
  history_days: number;
  has_sufficient_history: boolean;
}

export interface StartResponse {
  status: string;
  id: number;
  warnings: string[];
}

export interface ConnectionTest {
  status: "ok";
  balances: Record<string, number>;
}

export interface PositionRow {
  id: number;
  strategy_config: number;
  symbol: string;
  mode: string;
  entry_price: string;
  total_amount_base: string;
  total_quote_spent: string;
  is_fully_closed: boolean;
  first_buy_at: string | null;
  unrealized_pnl?: number | string | null;
  total_pnl?: number | string | null;
}

export interface ApiProblem {
  status: number | null;
  message: string;
  fields: Record<string, string[]>;
}

// ------------------------------------------------------------------ concept v1.1 : stratégie prête-à-l'emploi (admin) + applied
export type AppliedMode = "test" | "live";

export interface StrategyAsset {
  id?: number;
  exchange: string;
  symbol: string;
  allocation_pct: string; // % du capital alloué à cet actif (somme = 100 dans la stratégie)
}

export interface StrategyTemplate {
  id: number;
  name: string;
  slug: string;
  description: string;
  is_active: boolean;
  assets: StrategyAsset[];
  total_allocation_pct: string;
  created_by: number | null;
  created_at: string;
  updated_at: string;
}

export interface StrategyTemplateInput {
  name: string;
  slug: string;
  description?: string;
  is_active?: boolean;
  assets: { exchange: string; symbol: string; allocation_pct: string }[];
}

export interface PerAssetAmount {
  exchange: string;
  symbol: string;
  allocation_pct: string;
  amount: string;
}

export interface RuntimeConfig {
  id: number;
  exchange: string;
  symbol: string;
  balance_quote: string;
  is_active: boolean;
}

export interface AppliedStrategy {
  id: number;
  user: number;
  template: number;
  template_name: string;
  mode: AppliedMode;
  exchange_connection: number | null;
  allocated_amount: string;
  is_active: boolean;
  assets: StrategyAsset[];
  total_allocation_pct: string;
  per_asset_amounts: PerAssetAmount[];
  connector_required: boolean;
  runtime: RuntimeConfig[];
  created_at: string;
  updated_at: string;
}

export interface ApplyStrategyInput {
  template: number;
  mode: AppliedMode;
  exchange_connection?: number | null;
  allocated_amount?: string; // montant réservé ; le reliquat reste sur le compte
}
