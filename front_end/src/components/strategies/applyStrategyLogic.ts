/** Montant décimal normalisé (point), ou null si invalide. */
export function normDecimalSafe(v: string): string | null {
  const s = (v ?? "").trim().replace(/\s/g, "").replace(",", ".");
  if (s === "" || !/^-?\d*\.?\d+$/.test(s)) return null;
  return s;
}

export const quoteOf = (symbol: string) => symbol.split("/")[1] ?? "";

export function connectionLabel(c: { exchange: string; label: string }): string {
  return c.label ? `${c.label} (${c.exchange})` : c.exchange;
}
