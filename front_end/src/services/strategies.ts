import api from "./api";
import type {
  AppliedStrategy, ApplyStrategyInput, PositionRow, StartResponse, Strategy, StrategyTemplate, StrategyTemplateInput,
} from "../components/strategies/strategyTypes";

const list = <T,>(data: T[] | { results: T[] }): T[] => (Array.isArray(data) ? data : data.results);

/**
 * Concept v1.1 : une stratégie est CRÉÉE PAR UN ADMIN (template : actifs + % alloc),
 * un user applique une stratégie prête, choisit son capital réservé, démarre/arrête.
 * Le user NE PEUT PAS créer/modifier une stratégie ni les actifs/allocations.
 * `/strategy/strategies/` (runtime per-actif généré) = lecture + start/stop + positions.
 */
export const strategiesApi = {
  // ---- runtime (lecture seule user + start/stop) ----
  async list(): Promise<Strategy[]> {
    return list((await api.get<Strategy[] | { results: Strategy[] }>("/strategy/strategies/")).data);
  },
  /** Live : {confirm_live: true} obligatoire ; le serveur vérifie la connexion et les clés. */
  async start(id: number, confirmLive = false): Promise<StartResponse> {
    return (await api.post<StartResponse>(`/strategy/strategies/${id}/start/`, confirmLive ? { confirm_live: true } : {})).data;
  },
  async stop(id: number): Promise<{ status: string; id: number }> {
    return (await api.post<{ status: string; id: number }>(`/strategy/strategies/${id}/stop/`)).data;
  },
  async positions(): Promise<PositionRow[]> {
    return list((await api.get<PositionRow[] | { results: PositionRow[] }>("/execution/positions/")).data);
  },
};

/** Stratégies prêtes-à-l'emploi. Création/édition/suppression = ADMIN. */
export const templatesApi = {
  async list(): Promise<StrategyTemplate[]> {
    return list((await api.get<StrategyTemplate[] | { results: StrategyTemplate[] }>("/strategy/templates/")).data);
  },
  async get(id: number): Promise<StrategyTemplate> {
    return (await api.get<StrategyTemplate>(`/strategy/templates/${id}/`)).data;
  },
  /** ADMIN uniquement (403 sinon). assets : somme allocations = 100. */
  async create(input: StrategyTemplateInput): Promise<StrategyTemplate> {
    return (await api.post<StrategyTemplate>("/strategy/templates/", input)).data;
  },
  async update(id: number, patch: Partial<StrategyTemplateInput>): Promise<StrategyTemplate> {
    return (await api.patch<StrategyTemplate>(`/strategy/templates/${id}/`, patch)).data;
  },
  async remove(id: number): Promise<void> {
    await api.delete(`/strategy/templates/${id}/`);
  },
};

/** Stratégie appliquée par le user. Seul le capital réservé est réglable + start/stop. */
export const appliedApi = {
  async list(): Promise<AppliedStrategy[]> {
    return list((await api.get<AppliedStrategy[] | { results: AppliedStrategy[] }>("/strategy/applied/")).data);
  },
  async apply(input: ApplyStrategyInput): Promise<AppliedStrategy> {
    return (await api.post<AppliedStrategy>("/strategy/applied/", input)).data;
  },
  /** Réserver plus / retirer du capital. Le reliquat reste sur le compte. Rien d'autre modifiable. */
  async setAmount(id: number, allocatedAmount: string): Promise<AppliedStrategy> {
    return (await api.post<AppliedStrategy>(`/strategy/applied/${id}/set-amount/`, { allocated_amount: allocatedAmount })).data;
  },
  /** Live : {confirm_live:true} + connexion active + clés vérifiées. */
  async start(id: number, confirmLive = false): Promise<{ status: string; id: number }> {
    return (await api.post(`/strategy/applied/${id}/start/`, confirmLive ? { confirm_live: true } : {})).data;
  },
  async stop(id: number): Promise<{ status: string; id: number; note?: string }> {
    return (await api.post(`/strategy/applied/${id}/stop/`)).data;
  },
  /** Retirer la stratégie appliquée (après stop). */
  async remove(id: number): Promise<void> {
    await api.delete(`/strategy/applied/${id}/`);
  },
};
