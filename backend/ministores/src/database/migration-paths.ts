import { join } from 'node:path';

// Carpeta donde está este archivo: src/database en local, dist/database en Docker
const carpeta = import.meta.dirname;

export const ministoresMigrations = [
  join(carpeta, 'migrations', 'ministores', '*{.ts,.js}'),
];


export const mediaMigrations = [
  join(carpeta, 'migrations', 'media', '*{.ts,.js}'),
];