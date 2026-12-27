import 'reflect-metadata';
import { DataSource } from 'typeorm';
import { ministoresMigrations } from './migration-paths.js';

const ministoresDatabaseUrl = process.env.DATABASE_URL;

if (!ministoresDatabaseUrl) {
  throw new Error('DATABASE_URL is required for ministores migrations');
}

export default new DataSource({
  type: 'postgres',
  url: ministoresDatabaseUrl,
  entities: [],
  migrations: ministoresMigrations,
  synchronize: false,
  logging: false,
});
