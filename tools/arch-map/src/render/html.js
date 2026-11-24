import fs from 'node:fs';
import path from 'node:path';
import { read } from '../util.js';

const VIEWER_DIR = path.join(import.meta.dirname, '..', 'viewer');

/** Página autocontenida: datos + CSS + JS embebidos (funciona offline, sin servidor). */
export function renderHtml(model) {
  const css = read(path.join(VIEWER_DIR, 'viewer.css'));
  const js = read(path.join(VIEWER_DIR, 'viewer.js'));
  const template = read(path.join(VIEWER_DIR, 'viewer.html'));
  // "</" dentro de un <script> cerraría la etiqueta antes de tiempo.
  const data = JSON.stringify(model).replace(/</g, '\\u003c');
  // Vistas adicionales (fragmentos que comparten el ámbito de viewer.js), en orden alfabético.
  const viewsDir = path.join(VIEWER_DIR, 'views');
  const views = fs
    .readdirSync(viewsDir)
    .filter((f) => f.endsWith('.js'))
    .sort()
    .map((f) => read(path.join(viewsDir, f)))
    .join('\n');
  return template
    .replace('/*__CSS__*/', () => css)
    .replace('/*__DATA__*/null', () => data)
    .replace('/*__JS__*/', () => js.replace('/*__VIEWS__*/', () => views));
}
