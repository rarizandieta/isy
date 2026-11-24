import type { PricingModel } from '../database/schema.js';

/** Redondea a 2 decimales (centavos). */
export function roundMoney(n: number): number {
  return Math.round((n + Number.EPSILON) * 100) / 100;
}

/** ¿Este modelo de precio necesita un precio numérico? */
export function pricingNeedsPrice(pricing: PricingModel): boolean {
  return pricing === 'fixed' || pricing === 'from' || pricing === 'per_unit';
}

/**
 * Estimado = (precio + extras por unidad) × cantidad.
 *  - quote: nulo (lo define el proveedor al cotizar).
 *  - free: 0.
 * Siempre lo calcula el servidor; nunca se acepta el que mande el cliente.
 */
export function computeEstimate(
  pricing: PricingModel,
  price: number | null,
  quantity: number,
  extrasPerUnit: number,
): number | null {
  if (pricing === 'quote') return null;
  if (pricing === 'free') return 0;
  if (price === null) return null;
  return roundMoney((price + extrasPerUnit) * quantity);
}

/** numeric de Postgres llega como string; null se conserva. */
export function toNumber(value: string | null | undefined): number | null {
  return value === null || value === undefined ? null : Number(value);
}
