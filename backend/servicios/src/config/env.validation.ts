/**
 * Configuración de entorno del servicio de Servicios.
 *
 * Se usa en `ConfigModule.forRoot({ validate: validateEnv })` y también al
 * arrancar (antes de migrar). Falla rápido si falta algo obligatorio y convierte
 * los números para que el resto del código reciba números reales.
 *
 * Nota: este servicio NO recibe JWT_SECRET. La autenticación vive en el gateway;
 * aquí solo se confía en las cabeceras x-user-id / x-profile-id / x-profile-type
 * que el gateway inyecta (ver common/gateway-auth.guard.ts).
 */
export interface EnvConfig {
  PORT: number;
  DATABASE_URL: string;
  /** Tamaño máximo por archivo adjunto, en bytes. */
  MAX_FILE_BYTES: number;
  /** Máximo de archivos por solicitud. */
  MAX_FILES_PER_REQUEST: number;
  /** Tamaño máximo sumado de todos los adjuntos de una solicitud, en bytes. */
  MAX_REQUEST_BYTES: number;
  /** Base interna de ministores (dueño del catálogo de condados y sectores de cobertura). */
  MINISTORES_URL: string;
}

const MIB = 1024 * 1024;

function positiveInt(value: unknown, fallback: number): number {
  const parsed = Number(value);
  return Number.isInteger(parsed) && parsed > 0 ? parsed : fallback;
}

/**
 * Límites de subida leídos directamente de process.env. Hace falta fuera del contenedor de
 * Nest porque multer los necesita al declarar el interceptor (se evalúa al importar el módulo).
 */
export function uploadLimits(env: Record<string, unknown> = process.env) {
  return {
    maxFileBytes: positiveInt(env.MAX_FILE_BYTES, 10 * MIB),
    maxFiles: positiveInt(env.MAX_FILES_PER_REQUEST, 8),
    maxRequestBytes: positiveInt(env.MAX_REQUEST_BYTES, 25 * MIB),
  };
}

export function validateEnv(config: Record<string, unknown>): EnvConfig {
  const errors: string[] = [];

  const url = config.DATABASE_URL;
  if (typeof url !== 'string' || url.trim().length === 0) {
    errors.push('DATABASE_URL is required');
  } else if (!/^postgres(ql)?:\/\//.test(url)) {
    errors.push('DATABASE_URL must be a postgres:// connection string');
  }

  if (errors.length > 0) {
    throw new Error(`Invalid environment configuration:\n- ${errors.join('\n- ')}`);
  }

  return {
    PORT: positiveInt(config.PORT, 3003),
    DATABASE_URL: url as string,
    MAX_FILE_BYTES: positiveInt(config.MAX_FILE_BYTES, 10 * MIB),
    MAX_FILES_PER_REQUEST: positiveInt(config.MAX_FILES_PER_REQUEST, 8),
    MAX_REQUEST_BYTES: positiveInt(config.MAX_REQUEST_BYTES, 25 * MIB),
    MINISTORES_URL:
      typeof config.MINISTORES_URL === 'string' && config.MINISTORES_URL.trim()
        ? config.MINISTORES_URL.trim().replace(/\/+$/, '')
        : 'http://ministores:3002',
  };
}
