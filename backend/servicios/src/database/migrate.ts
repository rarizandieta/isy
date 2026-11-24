import { resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { Logger } from '@nestjs/common';
import { drizzle } from 'drizzle-orm/node-postgres';
import { migrate } from 'drizzle-orm/node-postgres/migrator';
import pg from 'pg';

const logger = new Logger('Migrations');
const sleep = (ms: number) => new Promise((r) => setTimeout(r, ms));

/**
 * Carpeta con las migraciones SQL generadas por drizzle-kit.
 * - Respeta MIGRATIONS_DIR si está definida.
 * - Si no, `./drizzle` junto a la raíz del proyecto (en la imagen Docker se copia
 *   al lado de `dist/`; con `nest start` el cwd es la raíz del proyecto).
 */
function resolveMigrationsFolder(): string {
  if (process.env.MIGRATIONS_DIR) return resolve(process.env.MIGRATIONS_DIR);
  return resolve(process.cwd(), 'drizzle');
}

/** Errores transitorios mientras Postgres arranca (contenedor recién levantado). */
function isTransientConnectionError(err: unknown): boolean {
  const code = (err as { code?: string } | null)?.code;
  return ['ECONNREFUSED', 'ENOTFOUND', 'ETIMEDOUT', 'ECONNRESET', '57P03', '08006', '08001'].includes(
    code ?? '',
  );
}

/**
 * Crea la base de datos si no existe.
 *
 * `infra/postgres/init.sql` solo corre cuando el volumen de Postgres es NUEVO. Quien
 * ya tenía el proyecto levantado no tendría la base `servicios`, así que el propio
 * servicio se asegura de ella (conectándose a la base de mantenimiento `postgres`).
 * Reintenta mientras Postgres termina de arrancar.
 */
export async function ensureDatabase(databaseUrl: string): Promise<void> {
  const target = new URL(databaseUrl);
  const dbName = decodeURIComponent(target.pathname.replace(/^\//, ''));
  // El nombre va entre comillas dobles en el DDL (no se puede parametrizar): se valida estricto.
  if (!/^[A-Za-z0-9_]{1,63}$/.test(dbName)) {
    throw new Error(`Nombre de base de datos inválido en DATABASE_URL: "${dbName}"`);
  }
  const admin = new URL(databaseUrl);
  admin.pathname = '/postgres';

  const maxAttempts = 30;
  for (let attempt = 1; ; attempt++) {
    const client = new pg.Client({ connectionString: admin.toString() });
    try {
      await client.connect();
      const found = await client.query('SELECT 1 FROM pg_database WHERE datname = $1', [dbName]);
      if (found.rowCount === 0) {
        try {
          await client.query(`CREATE DATABASE "${dbName}"`);
          logger.log(`Base de datos "${dbName}" creada (no existía).`);
        } catch (err) {
          // 42P04 = ya existe: otra instancia la creó entre el SELECT y el CREATE.
          if ((err as { code?: string }).code !== '42P04') throw err;
        }
      }
      return;
    } catch (err) {
      if (attempt < maxAttempts && isTransientConnectionError(err)) {
        logger.warn(`Postgres aún no responde (intento ${attempt}/${maxAttempts}); reintento en 1 s...`);
        await sleep(1000);
        continue;
      }
      throw err;
    } finally {
      await client.end().catch(() => undefined);
    }
  }
}

/**
 * Deja la base lista: la crea si falta y aplica las migraciones pendientes (crea las
 * tablas nuevas). Usa un pool propio de corta vida para poder correr aislada (CLI) o
 * al arrancar el servicio, sin depender del contenedor de Nest. Solo necesita
 * `drizzle-orm` + `pg` en ejecución (no drizzle-kit).
 */
export async function runMigrations(databaseUrl: string): Promise<void> {
  await ensureDatabase(databaseUrl);

  const migrationsFolder = resolveMigrationsFolder();
  const pool = new pg.Pool({ connectionString: databaseUrl });
  try {
    logger.log(`Aplicando migraciones desde ${migrationsFolder} ...`);
    await migrate(drizzle(pool), { migrationsFolder });
    logger.log('Migraciones al día.');
  } finally {
    await pool.end();
  }
}

// Permite correrlo como CLI: `node dist/database/migrate.js`.
const isDirectRun = (() => {
  if (!process.argv[1]) return false;
  return resolve(process.argv[1]) === fileURLToPath(import.meta.url);
})();

if (isDirectRun) {
  const databaseUrl = process.env.DATABASE_URL;
  if (!databaseUrl) {
    logger.error('DATABASE_URL es obligatoria para correr las migraciones.');
    process.exit(1);
  }
  runMigrations(databaseUrl)
    .then(() => {
      logger.log('Listo.');
      process.exit(0);
    })
    .catch((err: unknown) => {
      logger.error('Falló la migración', err instanceof Error ? err.stack : String(err));
      process.exit(1);
    });
}
