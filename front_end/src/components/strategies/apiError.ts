import axios from "axios";
import type { ApiProblem } from "./strategyTypes";

/** Erreur DRF -> message lisible + erreurs par champ. DRF renvoie {champ: [msgs]} ou {detail: "..."}. */
export function parseApiError(error: unknown): ApiProblem {
  if (!axios.isAxiosError(error)) return { status: null, message: "Erreur inattendue.", fields: {} };
  const status = error.response?.status ?? null;
  const data = error.response?.data as unknown;
  const fields: Record<string, string[]> = {};
  let detail: string | null = null;

  if (data && typeof data === "object" && !Array.isArray(data)) {
    for (const [key, value] of Object.entries(data as Record<string, unknown>)) {
      const messages = Array.isArray(value) ? value.map(String) : [String(value)];
      if (key === "detail" || key === "non_field_errors") detail = detail ?? messages[0];
      else fields[key] = messages;
    }
  }

  let message: string;
  if (status === null) message = "Serveur injoignable.";
  else if (status === 401) message = "Session expirée : reconnecte-toi.";
  else if (status === 403) message = "Accès refusé.";
  else if (status === 404) message = "Introuvable.";
  else if (status >= 500) message = `Erreur du serveur (${status}).`;
  else if (detail) message = detail;
  else if (Object.keys(fields).length) message = "Corrige les champs signalés.";
  else message = `Erreur (${status}).`;
  return { status, message, fields };
}
