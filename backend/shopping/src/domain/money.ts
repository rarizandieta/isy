/**
 * Dinero en CENTAVOS enteros para no acumular errores de coma flotante
 * (0.1 + 0.2 !== 0.3). En la base va como NUMERIC(12,2) (string con Drizzle).
 */

/** "12.50" | 12.5 -> 1250. null/vacío/no numérico -> null. */
export function toCents(value: string | number | null | undefined): number | null {
  if (value === null || value === undefined || value === '') return null;
  const n = typeof value === 'number' ? value : Number(value);
  if (!Number.isFinite(n)) return null;
  return Math.round(n * 100);
}

/** 1250 -> "12.50" (para guardar en NUMERIC). */
export const centsToDecimal = (cents: number): string => (cents / 100).toFixed(2);

/** 1250 -> 12.5 (para responder JSON). */
export const centsToNumber = (cents: number): number => Math.round(cents) / 100;

/** NUMERIC de la base -> número para JSON. */
export const decimalToNumber = (value: string | null | undefined): number | null => {
  const cents = toCents(value);
  return cents === null ? null : centsToNumber(cents);
};
