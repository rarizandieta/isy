import path from 'node:path';
import { ROOT, firstSentence, read, rel, walk } from '../util.js';

const READ_OPS = new Set(['get', 'exists', 'ttl', 'mget']);
const WRITE_OPS = new Set(['set', 'del', 'incr', 'expire', 'eval', 'setex']);

/**
 * Detecta qué servicios usan Redis, con qué prefijo de clave (`bl:`, `rl:`…) y
 * si leen, escriben o ambos. Se infiere por archivo: imports de ioredis +
 * claves en plantillas + operaciones invocadas.
 */
export function collectRedis(serviceDirs) {
  const usages = [];
  for (const { name, dir } of serviceDirs) {
    const files = walk(
      path.join(ROOT, dir, 'src'),
      (f) => f.endsWith('.ts') && !f.endsWith('.spec.ts'),
    );
    for (const file of files) {
      const text = read(file);
      if (!/from 'ioredis'/.test(text)) continue;

      const ops = new Set([...text.matchAll(/redis\.(\w+)\(/g)].map((m) => m[1]));
      const prefixes = new Set(
        [...text.matchAll(/[`'"]([a-z]{1,4}):(?:\$\{|[`'"])/g)].map((m) => `${m[1]}:`),
      );
      const reads = [...ops].some((o) => READ_OPS.has(o));
      const writes = [...ops].some((o) => WRITE_OPS.has(o));
      if (!reads && !writes) continue; // solo crea o cierra el cliente
      const doc = text.match(/\/\*\*([\s\S]*?)\*\//)?.[1];

      for (const prefix of prefixes.size ? prefixes : ['(sin prefijo)']) {
        usages.push({
          service: name,
          prefix,
          access: reads && writes ? 'lee y escribe' : writes ? 'escribe' : 'lee',
          ops: [...ops].filter((o) => READ_OPS.has(o) || WRITE_OPS.has(o)),
          purpose: firstSentence(doc),
          file: rel(file),
        });
      }
    }
  }
  return usages;
}
