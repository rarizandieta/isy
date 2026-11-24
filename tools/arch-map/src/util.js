import fs from 'node:fs';
import path from 'node:path';

/** Raíz del monorepo (tools/arch-map/src -> ../../..). */
export const ROOT = path.resolve(import.meta.dirname, '..', '..', '..');

const SKIP_DIRS = new Set(['node_modules', 'dist', '.git', 'build', '.dart_tool', 'coverage']);

export const exists = (p) => fs.existsSync(p);
export const read = (p) => fs.readFileSync(p, 'utf8');

/** Ruta relativa al monorepo, siempre con "/". */
export const rel = (p) => path.relative(ROOT, p).split(path.sep).join('/');

/** Recorre un directorio devolviendo los archivos que cumplan `accept`. */
export function walk(dir, accept = () => true, out = []) {
  if (!exists(dir)) return out;
  for (const entry of fs.readdirSync(dir, { withFileTypes: true })) {
    if (SKIP_DIRS.has(entry.name)) continue;
    const full = path.join(dir, entry.name);
    if (entry.isDirectory()) walk(full, accept, out);
    else if (accept(full)) out.push(full);
  }
  return out;
}

/** Índice de la llave/paréntesis que cierra la apertura en `openIdx` (o -1). */
export function matchClose(text, openIdx, open = '{', close = '}') {
  let depth = 0;
  for (let i = openIdx; i < text.length; i++) {
    const ch = text[i];
    if (ch === open) depth++;
    else if (ch === close) {
      depth--;
      if (depth === 0) return i;
    }
  }
  return -1;
}

/** Divide por comas de primer nivel (ignora las que van dentro de paréntesis). */
export function splitTop(str) {
  const parts = [];
  let depth = 0;
  let current = '';
  for (const ch of str) {
    if (ch === '(') depth++;
    if (ch === ')') depth--;
    if (ch === ',' && depth === 0) {
      parts.push(current);
      current = '';
    } else {
      current += ch;
    }
  }
  if (current.trim()) parts.push(current);
  return parts.map((p) => p.trim()).filter(Boolean);
}

/** Limpia un comentario JSDoc/`//` y devuelve su primera oración. */
export function firstSentence(raw) {
  if (!raw) return '';
  const text = raw
    .replace(/^\s*\/\*+/, '')
    .replace(/\*+\/\s*$/, '')
    .split('\n')
    .map((l) => l.replace(/^\s*(\*|\/\/)\s?/, '').trim())
    .filter(Boolean)
    .join(' ')
    .replace(/\s+/g, ' ')
    .trim();
  const m = text.match(/^(.+?\.(?=\s|$))/);
  return (m ? m[1] : text).slice(0, 260);
}

/** Enmascara secretos y credenciales embebidas en URLs. */
const SECRET_KEY = /(SECRET|PASSWORD|PASS|TOKEN|PRIVATE|API_KEY|_KEY)$/i;
export function maskEnv(key, value) {
  const str = String(value ?? '');
  if (SECRET_KEY.test(key)) return { value: '••••••', masked: true };
  const masked = str.replace(/\/\/([^:@/\s]+):([^@/\s]+)@/, '//$1:••••@');
  return { value: masked, masked: masked !== str };
}
