import crypto from 'node:crypto';
import fs from 'node:fs';
import path from 'node:path';
import { spawn } from 'node:child_process';
import { ROOT, exists, read, rel } from './util.js';
import { buildModel } from './model.js';
import { renderHtml } from './render/html.js';
import { renderMarkdown } from './render/markdown.js';

const OUT_DIR = path.join(ROOT, 'docs', 'arquitectura');
const args = new Set(process.argv.slice(2));

/** Huella del modelo sin la fecha de generación (para --check). */
const fingerprint = (model) =>
  crypto
    .createHash('sha256')
    .update(JSON.stringify({ ...model, generatedAt: null }))
    .digest('hex');

const model = buildModel();
const jsonPath = path.join(OUT_DIR, 'architecture.json');

if (args.has('--check')) {
  if (!exists(jsonPath)) {
    console.error('✗ No existe docs/arquitectura/architecture.json. Ejecuta: npm run build');
    process.exit(1);
  }
  const current = JSON.parse(read(jsonPath));
  if (fingerprint(current) !== fingerprint(model)) {
    console.error('✗ El mapa está desactualizado respecto al código. Ejecuta: npm run build');
    process.exit(1);
  }
  console.log('✓ El mapa de arquitectura está al día.');
  process.exit(0);
}

fs.mkdirSync(OUT_DIR, { recursive: true });
fs.writeFileSync(jsonPath, `${JSON.stringify(model, null, 2)}\n`);
fs.writeFileSync(path.join(OUT_DIR, 'index.html'), renderHtml(model));
fs.writeFileSync(path.join(OUT_DIR, 'architecture.md'), renderMarkdown(model));

const dbTables = model.databases.reduce((n, d) => n + d.tables.length, 0);
console.log(`✓ Mapa generado en ${rel(OUT_DIR)}/`);
console.log(
  `  ${model.nodes.length} nodos · ${model.edges.filter((e) => e.kind !== 'startup').length} conexiones · ` +
    `${model.endpoints.length} endpoints · ${model.databases.length} bases · ${dbTables} tablas · ${model.flows.length} flujos`,
);
if (model.warnings.length) {
  console.log(`\n⚠ ${model.warnings.length} aviso(s):`);
  for (const w of model.warnings) console.log(`  - ${w}`);
}

if (args.has('--open')) {
  const target = path.join(OUT_DIR, 'index.html');
  const cmd = process.platform === 'win32' ? 'cmd' : process.platform === 'darwin' ? 'open' : 'xdg-open';
  const cmdArgs = process.platform === 'win32' ? ['/c', 'start', '', target] : [target];
  spawn(cmd, cmdArgs, { detached: true, stdio: 'ignore' }).unref();
}
