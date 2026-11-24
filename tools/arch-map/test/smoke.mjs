/**
 * Prueba de humo del visor: abre docs/arquitectura/index.html en un navegador
 * headless (Edge/Chrome), recorre todas las vistas, hace clic en cada nodo,
 * conexión y tabla, y falla si el visor lanza algún error.
 *
 *   npm run smoke            (define BROWSER_PATH si no encuentra tu navegador)
 *
 * Lee el resultado por el protocolo de depuración (CDP): no depende de --dump-dom.
 */
import { spawn } from 'node:child_process';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';

const root = path.resolve(import.meta.dirname, '..', '..', '..');
const indexFile = path.join(root, 'docs', 'arquitectura', 'index.html');

const candidates = [
  process.env.BROWSER_PATH,
  'C:\\Program Files (x86)\\Microsoft\\Edge\\Application\\msedge.exe',
  'C:\\Program Files\\Microsoft\\Edge\\Application\\msedge.exe',
  'C:\\Program Files\\Google\\Chrome\\Application\\chrome.exe',
  '/usr/bin/google-chrome',
  '/usr/bin/chromium',
  '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome',
].filter(Boolean);
const browser = candidates.find((p) => fs.existsSync(p));
if (!browser) {
  console.log('⚠ No encontré Edge/Chrome (define BROWSER_PATH). Prueba omitida.');
  process.exit(0);
}
if (!fs.existsSync(indexFile)) {
  console.error('✗ Falta docs/arquitectura/index.html. Ejecuta: npm run build');
  process.exit(1);
}

const probe = `
<script>
(function () {
  const out = [], errors = [];
  addEventListener('error', (e) => errors.push(e.message + ' @' + (e.lineno || '')));
  const A = window.__arch;
  const click = (el) => el.dispatchEvent(new MouseEvent('click', { bubbles: true }));
  const run = (name, fn) => { try { fn(); } catch (e) { errors.push(name + ': ' + e.message); } };
  for (const tab of ['system', 'inside', 'security', 'data', 'api', 'flows']) {
    run('go ' + tab, () => A.go(tab));
    if (tab === 'system') {
      const nodes = document.querySelectorAll('.node'), edges = document.querySelectorAll('.edge');
      nodes.forEach((n) => run('node ' + n.dataset.id, () => click(n)));
      edges.forEach((e) => run('edge ' + e.dataset.id, () => click(e)));
      out.push('sistema: ' + nodes.length + ' nodos, ' + edges.length + ' conexiones');
    }
    if (tab === 'inside') {
      for (const svc of Object.keys(MODEL.components)) for (const merge of [true, false]) {
        run('inside ' + svc, () => { A.state.inside = { service: svc, selected: null, merge }; A.render(); });
        const els = Array.from(document.querySelectorAll('.cnode'));
        els.forEach((el) => run('cnode', () => click(el)));
        out.push('por dentro ' + svc + (merge ? ' (unido)' : '') + ': ' + els.length + ' piezas');
      }
    }
    if (tab === 'data') {
      for (const db of [...MODEL.databases.map((d) => d.id), 'all']) for (const all of [false, true]) {
        run('er ' + db, () => { A.state.db = db; A.state.erAll = all; A.state.erSel = null; A.state.dmode = 'er'; A.render(); });
        const els = Array.from(document.querySelectorAll('.er-t'));
        els.forEach((el) => run('er-table', () => click(el)));
        out.push('ER ' + db + (all ? ' (todas las columnas)' : '') + ': ' + els.length + ' tablas');
      }
      run('cards', () => { A.state.dmode = 'cards'; A.state.db = 'identity'; A.render(); });
      out.push('tarjetas identity: ' + document.querySelectorAll('.tbl').length);
      A.state.dmode = 'er';
    }
    if (tab === 'flows') for (const f of MODEL.flows) run('flow ' + f.id, () => { A.state.flow = f.id; A.render(); });
  }
  window.__SMOKE = { out, errors };
})();
</script>
</body>`;

const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const html = fs.readFileSync(indexFile, 'utf8').replace('</body>', () => probe);
const tmp = path.join(os.tmpdir(), `isy-arch-smoke-${process.pid}.html`);
fs.writeFileSync(tmp, html);
const profile = fs.mkdtempSync(path.join(os.tmpdir(), 'isy-arch-profile-'));
const port = 9300 + (process.pid % 500);

const proc = spawn(
  browser,
  ['--headless=new', '--disable-gpu', '--no-sandbox', `--remote-debugging-port=${port}`, `--user-data-dir=${profile}`, 'about:blank'],
  { stdio: 'ignore' },
);

async function cleanup() {
  // En Windows el navegador deja procesos hijos: se cierra el árbol completo.
  if (process.platform === 'win32' && proc.pid) {
    spawn('taskkill', ['/pid', String(proc.pid), '/T', '/F'], { stdio: 'ignore' });
  } else {
    proc.kill();
  }
  await sleep(1200);
  try { fs.rmSync(tmp, { force: true }); } catch { /* best effort */ }
  try { fs.rmSync(profile, { recursive: true, force: true, maxRetries: 5, retryDelay: 300 }); } catch { /* el SO lo limpiará */ }
}

async function main() {
  // 1) Esperar al navegador y a su pestaña.
  let target = null;
  for (let i = 0; i < 60 && !target; i++) {
    try {
      const list = await (await fetch(`http://127.0.0.1:${port}/json`)).json();
      target = list.find((t) => t.type === 'page');
    } catch { /* aún no arranca */ }
    if (!target) await sleep(250);
  }
  if (!target) throw new Error('No pude conectar con el navegador.');

  // 2) Mini cliente CDP.
  const ws = new WebSocket(target.webSocketDebuggerUrl);
  await new Promise((res, rej) => { ws.onopen = res; ws.onerror = () => rej(new Error('WebSocket CDP falló')); });
  let id = 0;
  const pending = new Map();
  ws.onmessage = (ev) => {
    const msg = JSON.parse(ev.data);
    if (msg.id && pending.has(msg.id)) { pending.get(msg.id)(msg); pending.delete(msg.id); }
  };
  const send = (method, params = {}) => new Promise((res) => { const n = ++id; pending.set(n, res); ws.send(JSON.stringify({ id: n, method, params })); });

  await send('Page.enable');
  await send('Page.navigate', { url: `file:///${tmp.replaceAll('\\', '/')}` });

  // 3) Esperar el resultado de la prueba.
  let result = null;
  for (let i = 0; i < 80 && !result; i++) {
    await sleep(250);
    const r = await send('Runtime.evaluate', { expression: 'JSON.stringify(window.__SMOKE ?? null)', returnByValue: true });
    const v = r.result?.result?.value;
    if (v && v !== 'null') result = JSON.parse(v);
  }
  ws.close();
  return result;
}

let result = null;
try {
  result = await main();
} catch (e) {
  console.error('✗ ' + e.message);
} finally {
  await cleanup();
}

if (!result) {
  console.error('✗ El visor no terminó de renderizar (¿error de sintaxis en el JS?).');
  process.exit(1);
}
for (const line of result.out) console.log('  ' + line);
if (result.errors.length) {
  console.error(`\n✗ ${result.errors.length} error(es) en el visor:`);
  for (const e of [...new Set(result.errors)]) console.error('  - ' + e);
  process.exit(1);
}
console.log('\n✓ El visor recorrió todas las vistas y clics sin errores.');
