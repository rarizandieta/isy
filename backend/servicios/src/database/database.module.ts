import { Global, Inject, Module, type OnModuleDestroy } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { drizzle, type NodePgDatabase } from 'drizzle-orm/node-postgres';
import pg from 'pg';
import { DRIZZLE, PG_POOL } from './database.constants.js';
import * as schema from './schema.js';

/** Handle de Drizzle ligado al esquema de `servicios`. */
export type Database = NodePgDatabase<typeof schema>;
/** Transacción de Drizzle (mismo API de consultas que `Database`). */
export type Tx = Parameters<Parameters<Database['transaction']>[0]>[0];
/** Lo que aceptan los helpers que pueden correr dentro o fuera de una transacción. */
export type DbOrTx = Database | Tx;

/**
 * Módulo global: expone un pool de pg compartido y una instancia de Drizzle
 * (token `DRIZZLE`). Las conexiones se abren bajo demanda y el pool se cierra al
 * apagar el servicio.
 */
@Global()
@Module({
  providers: [
    {
      provide: PG_POOL,
      useFactory: (config: ConfigService) =>
        new pg.Pool({ connectionString: config.getOrThrow<string>('DATABASE_URL') }),
      inject: [ConfigService],
    },
    {
      provide: DRIZZLE,
      useFactory: (pool: pg.Pool) => drizzle(pool, { schema }),
      inject: [PG_POOL],
    },
  ],
  exports: [DRIZZLE, PG_POOL],
})
export class DatabaseModule implements OnModuleDestroy {
  constructor(@Inject(PG_POOL) private readonly pool: pg.Pool) {}

  async onModuleDestroy(): Promise<void> {
    await this.pool.end();
  }
}
