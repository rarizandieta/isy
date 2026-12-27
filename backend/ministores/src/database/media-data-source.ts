import 'reflect-metadata';
import { DataSource } from 'typeorm';
import { mediaMigrations } from './migration-paths.js';

const mediaDatabaseUrl = process.env.MEDIA_DATABASE_URL;

if (!mediaDatabaseUrl) {
  throw new Error('MEDIA_DATABASE_URL is required for media migrations');
}

export default new DataSource({
  type: 'postgres',
  url: mediaDatabaseUrl,
  entities: [],
  migrations: mediaMigrations,
  synchronize: false,
  logging: false,
});
