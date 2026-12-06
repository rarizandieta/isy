/**
 * Configuración de entorno del servicio de Compras.
 *
 * Se usa en `ConfigModule.forRoot({ validate: validateEnv })` y también al arrancar
 * (antes de migrar). Falla rápido si falta algo obligatorio.
 *
 * Nota: este servicio NO recibe JWT_SECRET. La autenticación vive en el gateway; aquí
 * solo se confía en las cabeceras x-user-id / x-profile-id / x-profile-type que el
 * gateway inyecta (ver common/gateway-auth.guard.ts).
 */
export interface EnvConfig {
  PORT: number;
  DATABASE_URL: string;
  /** ministores en la red interna (precios, stock, estado de la tienda). */
  MINISTORES_URL: string;
  /** Tarifa de entrega local, en centavos. */
  DELIVERY_FEE_CENTS: number;
  /** Tarifa de envío nacional, en centavos. */
  SHIPPING_FEE_CENTS: number;
}

function positiveInt(value: unknown, fallback: number): number {
  const parsed = Number(value);
  return Number.isInteger(parsed) && parsed > 0 ? parsed : fallback;
}

/** "15.00" -> 1500. Acepta 0; vacío o inválido -> fallback. */
function feeCents(value: unknown, fallbackCents: number): number {
  if (value === undefined || value === null || value === '') return fallbackCents;
  const n = Number(value);
  return Number.isFinite(n) && n >= 0 && n <= 100_000 ? Math.round(n * 100) : fallbackCents;
}

export function validateEnv(config: Record<string, unknown>): EnvConfig {
  const errors: string[] = [];
  const url = config.DATABASE_URL;
  if (typeof url !== 'string' || url.trim().length === 0) {
    errors.push('DATABASE_URL is required');
  } else if (!/^postgres(ql)?:\/\//.test(url)) {
    errors.push('DATABASE_URL must be a postgres:// connection string');
  }
  const ministores = typeof config.MINISTORES_URL === 'string' && config.MINISTORES_URL.trim()
    ? config.MINISTORES_URL.trim().replace(/\/+$/, '')
    : 'http://ministores:3002';
  if (!/^https?:\/\//.test(ministores)) errors.push('MINISTORES_URL must be an http(s):// URL');

  if (errors.length > 0) {
    throw new Error(`Invalid environment configuration:\n- ${errors.join('\n- ')}`);
  }
  return {
    PORT: positiveInt(config.PORT, 3004),
    DATABASE_URL: url as string,
    MINISTORES_URL: ministores,
    DELIVERY_FEE_CENTS: feeCents(config.DELIVERY_FEE, 1500),
    SHIPPING_FEE_CENTS: feeCents(config.SHIPPING_FEE, 3000),
  };
}
