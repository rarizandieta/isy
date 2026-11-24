import { defineConfig } from 'drizzle-kit';

/**
 * drizzle-kit (solo en tiempo de diseño): `npm run db:generate` compara
 * src/database/schema.ts con las migraciones existentes y genera el SQL nuevo en
 * ./drizzle. En ejecución el servicio aplica esas migraciones por sí solo al
 * arrancar (src/database/migrate.ts), así que drizzle-kit NO va en la imagen.
 */
export default defineConfig({
  schema: './src/database/schema.ts',
  out: './drizzle',
  dialect: 'postgresql',
  dbCredentials: {
    url: process.env.DATABASE_URL ?? 'postgres://isy:isy@localhost:5432/servicios',
  },
  casing: 'snake_case',
  verbose: true,
  strict: true,
});
