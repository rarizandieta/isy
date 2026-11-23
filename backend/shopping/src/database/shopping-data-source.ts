import 'reflect-metadata';
import { DataSource } from 'typeorm';

const shoppingDatabaseUrl = process.env.DATABASE_URL;

if (!shoppingDatabaseUrl) {
  throw new Error('DATABASE_URL is required for shopping migrations');
}

export default new DataSource({
  type: 'postgres',
  url: shoppingDatabaseUrl,
  entities: [],
  migrations: ['src/database/migrations/shopping/*.ts'],
  synchronize: false,
  logging: false,
});
