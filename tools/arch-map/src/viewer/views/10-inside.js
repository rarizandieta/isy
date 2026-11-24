/* ---------- Vista: Por dentro (estructura interna de cada servicio) ---------- */
const CKIND = {
  controller: 'Controller', guard: 'Guard', filter: 'Filtro', service: 'Servicio', port: 'Puerto',
  adapter: 'Adaptador', table: 'Tabla', redis: 'Redis', lib: 'Librería', step: 'Paso', function: 'Función', peer: 'Servicio',
};
const CKIND_DESC = {
  controller: 'Recibe la petición HTTP y la delega. No contiene lógica de negocio.',
  guard: 'Decide si una petición puede continuar (aquí: valida el JWT).',
  filter: 'Traduce errores a respuestas HTTP.',
  service: 'Caso de uso / lógica de aplicación.',
  port: 'Contrato (clase abstracta). La aplicación depende de esto, no de la implementación concreta.',
  adapter: 'Implementación concreta de un puerto (base de datos, bcrypt, JWT, Redis…).',
  table: 'Tabla de la base de datos.',
  redis: 'Redis: estado efímero compartido.',
  lib: 'Librería externa relevante.',
  step: 'Paso del pipeline del gateway (se ejecutan en orden).',
  function: 'Función o middleware usado por el pipeline.',
  peer: 'Otro servicio de la plataforma.',
};
const CRANK = ['controller', 'guard', 'filter', 'step', 'service', 'port', 'function', 'adapter', 'table', 'redis', 'lib', 'peer'];
const CEDGE = {
  inject: { label: 'inyecta', color: 'var(--muted)' },
  binds: { label: 'implementado por', color: 'var(--c-port)' },
  guards: { label: 'protegido por', color: 'var(--c-guard)' },
  data: { label: 'lee / escribe datos', color: 'var(--c-table)' },
  redis: { label: 'usa Redis', color: 'var(--c-redis)' },
  lib: { label: 'usa librería', color: 'var(--c-lib)' },
  next: { label: 'siguiente paso', color: 'var(--c-step)' },
  proxy: { label: 'reenvía a', color: 'var(--c-peer)' },
};
const LAYER_CAPTION = {
  controller: 'Entrada HTTP', guard: 'Entrada HTTP', filter: 'Entrada HTTP', step: 'Pipeline', service: 'Aplicación',
  port: 'Contratos (puertos)', adapter: 'Infraestructura', function: 'Funciones', table: 'Base de datos',
  redis: 'Externos', lib: 'Externos', peer: 'Servicios destino',
};
const EXTERNAL = new Set(['table', 'redis', 'lib', 'peer']);

state.inside = { service: Object.keys(M.components ?? {})[0] ?? null, selected: null, merge: true };

/**
 * Une cada puerto con su implementación (según los bindings del módulo Nest) en un
 * solo nodo: el diagrama pierde una columna y se lee mejor. `rep` traduce un id
 * de clase al id del nodo que lo representa.
 */
function buildInsideGraph(graph, merge) {
  if (!merge) return { graph, rep: (id) => id };
  const byId = Object.fromEntries(graph.nodes.map((n) => [n.id, n]));
  const implOf = {};
  for (const e of graph.edges) if (e.kind === 'binds') implOf[e.from] = e.to;
  const portOf = Object.fromEntries(Object.entries(implOf).map(([p, i]) => [i, p]));
  const rep = (id) => portOf[id] ?? id;

  const nodes = graph.nodes
    .filter((n) => !portOf[n.id])
    .map((n) => (implOf[n.id] ? { ...n, impl: byId[implOf[n.id]] } : n));
  const edges = [];
  for (const e of graph.edges) {
    if (e.kind === 'binds') continue;
    const from = rep(e.from), to = rep(e.to);
    if (from === to) continue;
    const found = edges.find((x) => x.from === from && x.to === to && x.kind === e.kind);
    if (found) found.ops = [...new Set([...(found.ops ?? []), ...(e.ops ?? [])])];
    else edges.push({ ...e, from, to });
  }
  return { graph: { ...graph, nodes, edges }, rep };
}

function layoutComponents(graph) {
  const layer = Object.fromEntries(graph.nodes.map((n) => [n.id, 0]));
  for (let i = 0; i < graph.nodes.length + 2; i++) {
    let changed = false;
    for (const e of graph.edges) {
      if (layer[e.from] === undefined || layer[e.to] === undefined) continue;
      if (layer[e.to] < layer[e.from] + 1) { layer[e.to] = layer[e.from] + 1; changed = true; }
    }
    if (!changed) break;
  }
  const core = graph.nodes.filter((n) => !EXTERNAL.has(n.kind));
  const maxCore = core.length ? Math.max(...core.map((n) => layer[n.id])) : 0;
  for (const n of graph.nodes) if (EXTERNAL.has(n.kind)) layer[n.id] = maxCore + 1;

  const cols = {};
  for (const n of graph.nodes) (cols[layer[n.id]] ??= []).push(n);
  const rank = (n) => CRANK.indexOf(n.kind);
  for (const col of Object.values(cols)) col.sort((a, b) => rank(a) - rank(b) || a.name.localeCompare(b.name));

  // Un par de pasadas de baricentro para reducir cruces.
  const order = {};
  const keys = Object.keys(cols).map(Number).sort((a, b) => a - b);
  keys.forEach((k) => cols[k].forEach((n, i) => { order[n.id] = i; }));
  for (let pass = 0; pass < 2; pass++) {
    for (const k of keys.slice(1)) {
      const bary = (n) => {
        const ps = graph.edges.filter((e) => e.to === n.id && layer[e.from] < k).map((e) => order[e.from]);
        return ps.length ? ps.reduce((a, b) => a + b, 0) / ps.length : order[n.id];
      };
      cols[k].sort((a, b) => bary(a) - bary(b) || rank(a) - rank(b));
      cols[k].forEach((n, i) => { order[n.id] = i; });
    }
  }

  const NW = 226, GAP_X = 120, GAP_Y = 14, TOP = 56, LEFT = 30;
  const hOf = (n) => (n.kind === 'table' || n.kind === 'lib' || n.kind === 'redis' ? 58 : 70);
  const heights = keys.map((k) => cols[k].reduce((s2, n) => s2 + hOf(n), 0) + GAP_Y * (cols[k].length - 1));
  const maxH = Math.max(...heights, 1);
  const pos = {};
  keys.forEach((k, ci) => {
    let y = TOP + (maxH - heights[ci]) / 2;
    for (const n of cols[k]) {
      pos[n.id] = { x: LEFT + ci * (NW + GAP_X), y, w: NW, h: hOf(n), node: n, col: ci };
      y += hOf(n) + GAP_Y;
    }
  });
  const captions = keys.map((k, ci) => ({
    x: LEFT + ci * (NW + GAP_X),
    text: [...new Set(cols[k].map((n) => LAYER_CAPTION[n.kind]))].slice(0, 2).join(' / '),
  }));
  return { pos, captions, bounds: { w: LEFT * 2 + keys.length * (NW + GAP_X) - GAP_X, h: TOP + maxH + 40 } };
}

function reachTables(graph, startId) {
  const out = {};
  const seen = new Set([startId]);
  const queue = [startId];
  while (queue.length) {
    const cur = queue.shift();
    for (const e of graph.edges.filter((x) => x.from === cur)) {
      const t = graph.nodes.find((n) => n.id === e.to);
      if (t?.kind === 'table') {
        const set = (out[t.id] ??= new Set());
        for (const o of e.ops ?? []) set.add(o);
      }
      if (!seen.has(e.to)) { seen.add(e.to); queue.push(e.to); }
    }
  }
  return out;
}

function viewInside() {
  const services = Object.keys(M.components ?? {});
  if (!services.length) return h('div', { class: 'page' }, h('p', { class: 'muted', text: 'No se detectaron clases en los servicios.' }));
  if (!services.includes(state.inside.service)) state.inside.service = services[0];
  const svc = state.inside.service;
  const merge = state.inside.merge !== false;
  const { graph, rep } = buildInsideGraph(M.components[svc], merge);
  if (state.inside.selected) state.inside.selected = rep(state.inside.selected);

  const svg = s('svg', { role: 'img', 'aria-label': `Estructura interna de ${svc}` });
  const panel = h('aside', { class: 'panel', 'aria-label': 'Detalle', 'aria-live': 'polite' });
  const pz = makePanZoom(svg, `inside:${svc}:${merge}`, () => { state.inside.selected = null; redraw(); });
  let bounds = { w: 1, h: 1 };

  const redraw = () => {
    const { pos, captions, bounds: b } = layoutComponents(graph);
    bounds = b;
    svg.replaceChildren();
    const vp = s('g', {});
    svg.append(vp);

    const defs = s('defs', {});
    for (const [k, v] of Object.entries(CEDGE)) {
      defs.append(s('marker', { id: `ca-${k}`, viewBox: '0 0 10 10', refX: 9, refY: 5, markerWidth: 7, markerHeight: 7, orient: 'auto-start-reverse' },
        s('path', { d: 'M0 0 L10 5 L0 10 z', style: { fill: v.color } })));
    }
    vp.append(defs);

    for (const c of captions) vp.append(s('text', { class: 'collab', x: c.x, y: 32, text: c.text }));

    const sel = state.inside.selected;
    const rel = new Set();
    if (sel) {
      rel.add(sel);
      for (const e of graph.edges) {
        if (e.from === sel) rel.add(e.to);
        if (e.to === sel) rel.add(e.from);
      }
    }

    const edgeLayer = s('g', {});
    const labels = [];
    graph.edges.forEach((e, i) => {
      const a = pos[e.from], b2 = pos[e.to];
      if (!a || !b2) return;
      const t = e.kind === 'data' ? 0.62 : 0.5;
      const { d, mid } = hCurve(a.x + a.w, a.y + a.h / 2, b2.x, b2.y + b2.h / 2, t);
      const dim = sel && !(e.from === sel || e.to === sel);
      const g = s('g', { class: `cedge ${e.kind}${dim ? ' dim' : ''}` },
        s('path', { class: 'line', d, style: { stroke: CEDGE[e.kind]?.color ?? 'var(--muted)' }, 'marker-end': `url(#ca-${e.kind})` }),
        s('path', { class: 'hit', d }));
      edgeLayer.append(g);
      const label = e.kind === 'data' ? (e.ops ?? []).join(' ') : e.kind === 'redis' ? e.label : e.kind === 'proxy' ? e.label : e.kind === 'lib' ? e.label : '';
      if (label) labels.push({ g, mid, text: label, i });
    });
    vp.append(edgeLayer);

    for (const p of Object.values(pos)) {
      const n = p.node;
      const color = `var(--c-${n.kind})`;
      const dim = sel && !rel.has(n.id);
      const sub = n.impl ? `↳ ${n.impl.name}` : n.kind === 'table' ? (n.entity ?? '') : n.kind === 'controller' ? `${n.endpoints ?? 0} endpoints` : n.kind === 'port' ? `${n.methods.length} operaciones` : (n.module ?? (n.file ? n.file.split('/').pop() : ''));
      const kindText = n.kind === 'table' ? `TABLA · ${n.db}` : n.impl ? `${CKIND[n.kind]} ➜ ${CKIND[n.impl.kind]}` : CKIND[n.kind];
      const g = s('g', {
        class: `cnode${sel === n.id ? ' selected' : ''}${dim ? ' dim' : ''}`, transform: `translate(${p.x} ${p.y})`, tabindex: 0, role: 'button',
        'aria-label': `${CKIND[n.kind]} ${n.name}`,
        onclick: (ev) => { ev.stopPropagation(); state.inside.selected = n.id; redraw(); },
        onkeydown: (ev) => { if (ev.key === 'Enter' || ev.key === ' ') { ev.preventDefault(); state.inside.selected = n.id; redraw(); } },
      },
      s('rect', { class: 'body', width: p.w, height: p.h, rx: 12, style: { stroke: color } }),
      s('text', { class: 'kind', x: 12, y: 18, style: { fill: color }, text: kindText }),
      s('text', { class: 'nm', x: 12, y: 36, text: trunc(n.name, 29) }),
      sub ? s('text', { class: 'sub', x: 12, y: p.h - 10, text: trunc(sub, 38) }) : null);
      vp.append(g);
    }

    for (const l of labels) {
      const t = s('text', { x: l.mid[0], y: l.mid[1] + 4, 'text-anchor': 'middle', class: l.g.getAttribute('class').includes('data') ? 'ops' : '', text: trunc(l.text, 24) });
      l.g.append(t);
      labelBg(l.g, t);
    }

    pz.setContent(vp, bounds);
    renderInsidePanel(panel, graph);
  };

  const pick = h('div', { class: 'flow-pick', role: 'group', 'aria-label': 'Servicio' }, services.map((sv) =>
    h('button', {
      type: 'button', 'aria-pressed': String(sv === svc), text: `${KIND_ICON[nodeById[sv]?.kind] ?? ''} ${nodeById[sv]?.label ?? sv}`,
      onclick: () => { state.inside.service = sv; state.inside.selected = null; render(); },
    })));

  const legendKinds = [...new Set(graph.nodes.map((n) => n.kind))].sort((a, b) => CRANK.indexOf(a) - CRANK.indexOf(b));
  const legend = h('div', { class: 'legend kinds', 'aria-label': 'Leyenda' }, legendKinds.map((k) =>
    h('span', {}, h('b', { style: { borderColor: `var(--c-${k})` } }), CKIND[k])),
  h('span', { class: 'muted', text: 'Línea punteada = implementado por · C/R/U/D = operaciones sobre la tabla' }));

  const hasBindings = M.components[svc].edges.some((e) => e.kind === 'binds');
  const canvas = h('div', { class: 'canvas' }, svg, h('div', { class: 'toolbar' },
    hasBindings ? h('label', {}, h('input', { type: 'checkbox', checked: merge || null, onchange: (e) => { state.inside.merge = e.target.checked; render(); } }), 'Unir puerto + implementación') : null,
    zoomControls(pz)), legend);
  const root = h('div', { class: 'fill' },
    h('div', { class: 'modebar' }, pick,
      h('span', { class: 'muted', text: graph.style === 'pipeline'
        ? 'El gateway no usa clases de dominio: su "por dentro" es el pipeline de middlewares, en orden.'
        : 'Arquitectura por capas: controller → aplicación → puertos → adaptadores → datos. Clic en cualquier pieza.' })),
    h('div', { class: 'system' }, canvas, panel));
  state.afterMount = redraw;
  return root;
}

function renderInsidePanel(panel, graph) {
  panel.replaceChildren();
  const id = state.inside.selected;
  const n = graph.nodes.find((x) => x.id === id);
  if (!n) {
    const counts = {};
    for (const x of graph.nodes) counts[x.kind] = (counts[x.kind] ?? 0) + 1;
    put(panel, 
      h('h2', { text: `${nodeById[state.inside.service]?.label ?? state.inside.service} por dentro` }),
      h('p', { class: 'hint', text: 'Haz clic en una pieza para ver qué hace, quién la usa, a qué tablas llega y con qué operaciones.' }),
      h('h3', { text: 'Resumen' }),
      h('p', {}, Object.entries(counts).map(([k, v]) => {
        const name = CKIND[k].toLowerCase();
        const plural2 = v === 1 ? name : name.endsWith('ón') ? `${name.slice(0, -2)}ones` : `${name}s`;
        return h('span', { class: 'chip', text: `${v} ${plural2}` });
      })),
    );
    if (graph.modules?.length) {
      put(panel, h('h3', { text: 'Módulos Nest' }),
        h('ul', { class: 'list' }, graph.modules.map((m) => h('li', {},
          h('strong', { text: m.name }),
          h('div', { class: 'muted', text: `controllers: ${m.controllers.join(', ') || '—'}` }),
          h('div', { class: 'muted', text: `providers: ${m.providers.join(', ') || '—'}` }),
          m.imports.length ? h('div', { class: 'muted', text: `importa: ${m.imports.join(', ')}` }) : null))));
    }
    return;
  }

  const byId = Object.fromEntries(graph.nodes.map((x) => [x.id, x]));
  const link = (nid) => h('button', { class: 'linkish', type: 'button', text: byId[nid]?.name ?? nid, onclick: () => { state.inside.selected = nid; state.redraw2?.(); render(); } });
  const uses = graph.edges.filter((e) => e.from === n.id);
  const usedBy = graph.edges.filter((e) => e.to === n.id);

  put(panel, 
    h('h2', { text: n.name }),
    h('p', {}, h('span', { class: 'badge', style: { color: `var(--c-${n.kind})` }, text: CKIND[n.kind] }), ' ', n.module ? h('span', { class: 'badge', text: n.module }) : null),
    h('p', { text: n.doc || CKIND_DESC[n.kind] }),
    n.doc ? h('p', { class: 'muted', text: CKIND_DESC[n.kind] }) : null,
    n.file ? h('p', {}, h('code', { text: n.file })) : null,
  );

  if (n.impl) {
    put(panel, h('h3', { text: 'Implementación (binding del módulo)' }),
      h('p', {}, h('span', { class: 'badge', style: { color: `var(--c-${n.impl.kind})` }, text: CKIND[n.impl.kind] }), ' ', h('strong', { text: n.impl.name })),
      n.impl.doc ? h('p', { text: n.impl.doc }) : null,
      h('p', {}, h('code', { text: n.impl.file })),
      n.impl.methods?.length ? h('details', {}, h('summary', { text: `${n.impl.methods.length} métodos públicos` }), h('p', {}, n.impl.methods.map((m) => h('code', { class: 'chip', text: m })))) : null);
  }

  if (n.kind === 'table') {
    const dbo = M.databases.find((d) => d.id === n.db);
    const t = dbo?.tables.find((x) => x.name === n.name);
    put(panel, h('dl', { class: 'kv' },
      h('dt', { text: 'Base' }), h('dd', { text: n.db }),
      h('dt', { text: 'Entidad ORM' }), h('dd', { text: n.entity ?? '— (Drizzle: sin entidad)' }),
      h('dt', { text: 'Columnas' }), h('dd', { text: String(t?.columns.length ?? '—') })),
      h('button', { class: 'btn small', type: 'button', text: 'Ver en el diagrama ER', onclick: () => go('data', { db: n.db, erSel: n.name, dmode: 'er' }) }));
  }

  if (n.kind === 'controller') {
    const eps = M.endpoints.filter((e) => e.service === state.inside.service && e.controller === n.name);
    put(panel, h('h3', { text: `Endpoints (${eps.length})` }),
      h('ul', { class: 'list' }, eps.map((e) => h('li', {}, h('span', { class: `badge m-${e.method}`, text: e.method }), ' ', h('code', { text: e.publicPath ?? e.path }), e.doc ? h('div', { class: 'muted', text: e.doc }) : null))),
      h('button', { class: 'btn small', type: 'button', text: 'Ver en API y rutas', onclick: () => go('api', { svc: state.inside.service, q: n.name, access: '' }) }));
  }

  if (n.methods?.length && n.kind !== 'table') {
    put(panel, h('h3', { text: n.kind === 'port' ? 'Contrato (operaciones)' : 'Métodos públicos' }),
      h('details', { open: n.methods.length <= 8 || null }, h('summary', { text: `${n.methods.length}` }),
        h('p', {}, n.methods.map((m) => h('code', { class: 'chip', text: m })))));
  }

  if (n.kind === 'controller' || n.kind === 'service' || n.kind === 'port' || n.kind === 'step' || n.kind === 'function') {
    const reach = reachTables(graph, n.id);
    const rows = Object.entries(reach);
    if (rows.length) {
      put(panel, h('h3', { text: `Tablas que puede tocar (${rows.length})` }),
        h('ul', { class: 'list' }, rows.map(([tid, ops]) => h('li', {}, link(tid), ' ', h('span', { class: 'ops', text: ORDER_OPS.filter((o) => ops.has(o)).join('') })))));
    }
  }

  if (n.kind === 'guard') {
    const sec = (M.security?.validators ?? []).find((v) => v.guard === n.name);
    if (sec) {
      put(panel, h('h3', { text: 'Qué valida' }),
        h('p', {}, h('span', { class: sec.checksBlocklist ? 'yes' : 'no', text: sec.checksBlocklist ? '✓ consulta la blocklist' : '✗ no consulta la blocklist' }), ' · ', sec.how),
        h('button', { class: 'btn small', type: 'button', text: 'Ver seguridad y tokens', onclick: () => go('security') }));
    }
  }

  if (uses.length) {
    put(panel, h('h3', { text: 'Usa' }),
      h('ul', { class: 'list' }, uses.map((e) => h('li', {}, h('span', { class: 'muted', text: `${CEDGE[e.kind]?.label ?? e.kind} → ` }), link(e.to), e.ops?.length ? [' ', h('span', { class: 'ops', text: e.ops.join('') })] : null, e.label && e.kind === 'redis' ? [' ', h('code', { text: e.label })] : null))));
  }
  if (usedBy.length) {
    put(panel, h('h3', { text: 'Lo usan' }),
      h('ul', { class: 'list' }, usedBy.map((e) => h('li', {}, link(e.from), ' ', h('span', { class: 'muted', text: `(${CEDGE[e.kind]?.label ?? e.kind})` }), e.ops?.length ? [' ', h('span', { class: 'ops', text: e.ops.join('') })] : null))));
  }
}
const ORDER_OPS = ['C', 'R', 'U', 'D'];

VIEWS.inside = viewInside;
