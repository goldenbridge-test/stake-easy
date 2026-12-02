import api from "./api";
import type { Asset, Connection, ConnectionInput, ConnectionTest } from "../components/strategies/strategyTypes";

const list = <T,>(data: T[] | { results: T[] }): T[] => (Array.isArray(data) ? data : data.results);

// Clés API : le secret n'est JAMAIS renvoyé par le serveur (écriture seule) ; la clé n'est renvoyée que masquée.
export const exchangesApi = {
  async listConnections(): Promise<Connection[]> {
    return list((await api.get<Connection[] | { results: Connection[] }>("/exchanges/connections/")).data);
  },
  /** Le serveur teste les clés auprès de l'exchange AVANT de sauvegarder (400 si refusées). */
  async createConnection(input: ConnectionInput): Promise<Connection> {
    return (await api.post<Connection>("/exchanges/connections/", input)).data;
  },
  async testConnection(id: number): Promise<ConnectionTest> {
    return (await api.post<ConnectionTest>(`/exchanges/connections/${id}/test/`)).data;
  },
  async deleteConnection(id: number): Promise<void> {
    await api.delete(`/exchanges/connections/${id}/`);
  },
  async listAssets(exchange: string): Promise<Asset[]> {
    return list((await api.get<Asset[] | { results: Asset[] }>("/exchanges/assets/", { params: { exchange } })).data);
  },
};
