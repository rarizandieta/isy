(() => {
  'use strict';
  const M = MODEL;
  const SVG_NS = 'http://www.w3.org/2000/svg';

  /* ------------------------------------------------------------------ */
  /* Utilidades DOM (todo el texto entra por textContent: sin innerHTML) */
  /* ------------------------------------------------------------------ */
  function append(el, kids) {
    for (const k of kids.flat(Infinity)) {
      if (k == null || k === false) continue;
      el.append(k.nodeType ? k : document.createTextNode(String(k)));
    }
  }
  function make(create, tag, props, kids) {
    const el = create(tag);
    for (const [k, v] of Object.entries(props || {})) {
      if (v == null || v === false) continue;
      if (k === 'class') el.setAttribute('class', v);
      else if (k === 'text') el.textContent = v;
      else if (k === 'style' && typeof v === 'object') Object.assign(el.style, v);
      else if (k.startsWith('on')) el.addEventListener(k.slice(2), v);
      else el.setAttribute(k, v === true ? '' : v);
    }
    append(el, kids);
    return el;
  }
  const h = (tag, props, ...kids) => make((t) => document.createElement(t), tag, props, kids);
  const s = (tag, props, ...kids) => make((t) => document.createElementNS(SVG_NS, t), tag, props, kids);
  /** Como el append nativo, pero ignora null/false (el nativo escribiría "null"). */
  const put = (el, ...kids) => { append(el, kids); return el; };
  const $ = (sel, root = document) => root.querySelector(sel);

  const KIND_ICON = { client: '📱', edge: '🛡️', gateway: '🚪', service: '⚙️', database: '🗄️', postgres: '🐘', redis: '⚡', tool: '🔧', other: '⚙️' };
  const KIND_NAME = {
    client: 'Cliente', edge: 'Borde', gateway: 'Gateway', service: 'Microservicio',
    database: 'Base de datos', postgres: 'Servidor PostgreSQL', redis: 'Caché', tool: 'Herramienta de desarrollo', other: 'Servicio',
  };
  const EDGE_NAME = {
    https: 'Tráfico de la app', proxy: 'Reverse proxy', sql: 'Conexión SQL',
    redis: 'Uso de Redis (R lee · W escribe)', http: 'Llamada HTTP entre servicios', startup: 'Orden de arranque (depends_on)',
    trust: 'Confianza por secreto compartido (sin llamada de red)',
  };
  const nodeById = Object.fromEntries(M.nodes.map((n) => [n.id, n]));
  /** Nombre visible: las bases llevan "BD" para no confundirlas con el servicio dueño. */
  const nameOf = (n) => (n.kind === 'database' ? `BD ${n.label}` : n.label);
  const kindVar = (kind) => `var(--k-${kind === 'other' ? 'service' : kind})`;
  const trunc = (str, n) => (str.length > n ? `${str.slice(0, n - 1)}…` : str);
  const plural = (n, one, many) => `${n} ${n === 1 ? one : many}`;

  /* ------------------------------------------------------------------ */
  /* Estado y navegación                                                  */
  /* ------------------------------------------------------------------ */
  const secFindings = (M.security?.findings ?? []).filter((f) => f.level === 'warn').length;
  const TABS = [
    { id: 'system', label: 'Sistema' },
    { id: 'inside', label: 'Por dentro' },
    { id: 'security', label: 'Seguridad y tokens', badge: secFindings },
    { id: 'data', label: 'Datos' },
    { id: 'api', label: 'API y rutas' },
    { id: 'flows', label: 'Flujos' },
  ];
  const state = {
    tab: TABS.some((t) => t.id === location.hash.slice(1)) ? location.hash.slice(1) : 'system',
    selected: null, // { type: 'node'|'edge', id }
    showStartup: false,
    hideDev: false,
    db: M.databases[0]?.id ?? null,
    flow: M.flows[0]?.id ?? null,
    q: '', svc: '', access: '', tq: '',
  };
  let viewport = { x: 0, y: 0, k: 1 };
  let needsFit = true;

  function go(tab, extra = {}) {
    Object.assign(state, extra);
    state.tab = tab;
    if (location.hash.slice(1) !== tab) history.replaceState(null, '', `#${tab}`);
    render();
  }

  /* ------------------------------------------------------------------ */
  /* Cabecera                                                             */
  /* ------------------------------------------------------------------ */
  function renderChrome() {
    $('#meta').textContent =
      `${new Date(M.generatedAt).toLocaleString('es')} · ${M.sources.length} archivos leídos`;
    const tabs = $('#tabs');
    tabs.replaceChildren(
      ...TABS.map((t) =>
        h('button', {
          class: 'tab', role: 'tab', type: 'button',
          'aria-selected': String(state.tab === t.id),
          onclick: () => go(t.id),
        }, t.label, t.badge ? h('span', { class: 'tab-badge', title: 'Hallazgos de seguridad', text: String(t.badge) }) : null),
      ),
    );
    const warn = $('#warnBtn');
    warn.textContent = M.warnings.length ? `⚠ ${plural(M.warnings.length, 'aviso', 'avisos')}` : '✓ Sin avisos';
    warn.className = `btn ${M.warnings.length ? 'warn' : 'ghost'}`;
    warn.onclick = openInfoDialog;
  }

  function openInfoDialog() {
    const dlg = $('#dlg');
    dlg.replaceChildren(
      h('div', { class: 'dlg-head' },
        h('h2', { text: 'Avisos y fuentes' }),
        h('button', { class: 'btn small', type: 'button', text: 'Cerrar', onclick: () => dlg.close() })),
      h('div', { class: 'dlg-body' },
        h('h3', { text: 'Avisos del generador' }),
        M.warnings.length
          ? h('ul', {}, M.warnings.map((w) => h('li', { text: w })))
          : h('p', { class: 'muted', text: 'Todo lo que el código declara es consistente con lo que está documentado.' }),
        h('h3', { text: `Archivos leídos (${M.sources.length})` }),
        h('ul', { class: 'mono' }, M.sources.map((f) => h('li', { text: f }))),
        h('p', { class: 'muted', text: 'Para regenerar: npm run build (dentro de tools/arch-map).' })),
    );
    dlg.showModal();
  }

  function initTheme() {
    const saved = localStorage.getItem('isy-arch-theme');
    const dark = saved ? saved === 'dark' : matchMedia('(prefers-color-scheme: dark)').matches;
    document.documentElement.dataset.theme = dark ? 'dark' : 'light';
    $('#themeBtn').onclick = () => {
      const next = document.documentElement.dataset.theme === 'dark' ? 'light' : 'dark';
      document.documentElement.dataset.theme = next;
      localStorage.setItem('isy-arch-theme', next);
    };
  }

  /* ------------------------------------------------------------------ */
  /* Vista: Sistema (grafo)                                               */
  /* ------------------------------------------------------------------ */
  const W = 184, H = 84, KH = 58, GROUP_PAD = 12, COL_GAP = 150, ROW_GAP = 30, X0 = 30, Y0 = 50;

  function computeLayout() {
    const nodes = M.nodes.filter((n) => !(state.hideDev && n.devOnly));
    const kids = (id) => nodes.filter((n) => n.parent === id);
    const tops = nodes.filter((n) => !n.parent);
    const rank = { postgres: 0, redis: 1, tool: 2 };
    const layers = {};
    for (const n of tops) (layers[n.layer] ??= []).push(n);
    for (const list of Object.values(layers)) list.sort((a, b) => (rank[a.kind] ?? 0) - (rank[b.kind] ?? 0));

    const widthOf = (n) => (kids(n.id).length ? W + GROUP_PAD * 2 : W);
    const heightOf = (n) => (kids(n.id).length ? 46 + kids(n.id).length * (KH + 10) + 4 : H);

    const layerKeys = Object.keys(layers).map(Number).sort((a, b) => a - b);
    const colH = {};
    for (const l of layerKeys) colH[l] = layers[l].reduce((sum, n) => sum + heightOf(n), 0) + ROW_GAP * (layers[l].length - 1);
    const maxH = Math.max(...Object.values(colH));

    const pos = {};
    let x = X0;
    for (const l of layerKeys) {
      let y = Y0 + (maxH - colH[l]) / 2;
      const colW = Math.max(...layers[l].map(widthOf));
      for (const n of layers[l]) {
        const w = widthOf(n), hgt = heightOf(n);
        pos[n.id] = { x: x + (colW - w) / 2, y, w, h: hgt, node: n };
        let cy = y + 46;
        for (const c of kids(n.id)) {
          pos[c.id] = { x: x + (colW - w) / 2 + GROUP_PAD, y: cy, w: W, h: KH, node: c };
          cy += KH + 10;
        }
        y += hgt + ROW_GAP;
      }
      x += colW + COL_GAP;
    }
    const bounds = { w: x - COL_GAP + X0, h: Y0 + maxH + 70 };
    return { pos, bounds, nodes };
  }

  function bezier(a, b, edge, bounds) {
    const dev = edge.kind === 'startup' ? 16 : 0;
    // Arista "hacia atrás" (p. ej. identity → gateway): sale por la izquierda y entra por la derecha.
    const back = (b.node.layer ?? 0) < (a.node.layer ?? 0);
    const x1 = back ? a.x : a.x + a.w, y1 = a.y + a.h / 2 + dev + (back ? 24 : 0);
    const x2 = back ? b.x + b.w : b.x, y2 = b.y + b.h / 2 + dev + (back ? 24 : 0);
    const skip = Math.abs((a.node.layer ?? 0) - (b.node.layer ?? 0)) > 1;
    let c1, c2;
    if (back) {
      c1 = [x1 - 55, y1]; c2 = [x2 + 55, y2];
    } else if (skip) {
      const ly = edge.from === 'app' ? Y0 - 30 : bounds.h - 30;
      c1 = [x1 + 70, ly]; c2 = [x2 - 70, ly];
    } else {
      const dx = Math.max(50, (x2 - x1) / 2);
      c1 = [x1 + dx, y1]; c2 = [x2 - dx, y2];
    }
    // Punto de la curva donde va la etiqueta. Las aristas que salen del mismo servicio
    // se reparten a distinta altura de la curva para que sus etiquetas no se pisen.
    const t = skip ? 0.5 : edge.kind === 'redis' ? 0.3 : edge.kind === 'sql' ? 0.72 : 0.5;
    const u = 1 - t;
    const mid = [
      u * u * u * x1 + 3 * u * u * t * c1[0] + 3 * u * t * t * c2[0] + t * t * t * x2,
      u * u * u * y1 + 3 * u * u * t * c1[1] + 3 * u * t * t * c2[1] + t * t * t * y2,
    ];
    return { d: `M${x1} ${y1} C${c1[0]} ${c1[1]} ${c2[0]} ${c2[1]} ${x2} ${y2}`, mid };
  }

  function nodePortsText(n) {
    if (n.ports?.length) return n.ports.map((p) => `${p.devOnly ? 'dev ' : ''}:${p.host}`).join(' · ');
    if (n.internalPort) return `:${n.internalPort} · red interna`;
    return '';
  }

  function drawNode(p) {
    const n = p.node;
    const color = kindVar(n.kind);
    const isGroup = Boolean(M.nodes.some((c) => c.parent === n.id));
    const g = s('g', {
      class: `node${isGroup ? ' group' : ''}${state.selected?.type === 'node' && state.selected.id === n.id ? ' selected' : ''}`,
      transform: `translate(${p.x} ${p.y})`, tabindex: 0, role: 'button',
      'aria-label': `${n.label}: ${KIND_NAME[n.kind] ?? n.kind}`, 'data-id': n.id,
      onclick: (e) => { e.stopPropagation(); select('node', n.id); },
      onkeydown: (e) => { if (e.key === 'Enter' || e.key === ' ') { e.preventDefault(); select('node', n.id); } },
    });
    g.append(s('rect', { class: 'body', width: p.w, height: p.h, rx: 14, style: { stroke: color } }));
    if (isGroup) {
      g.append(
        s('text', { class: 't1', x: 16, y: 26, text: `${KIND_ICON.postgres} ${n.label}` }),
        s('text', { class: 't2', x: 16, y: 41, text: `${nodePortsText(n) || 'red interna'} · una base por servicio` }),
      );
    } else if (n.kind === 'database') {
      g.append(
        s('text', { class: 't1', x: 14, y: 24, text: `${KIND_ICON.database} ${n.label}` }),
        s('text', { class: 't2', x: 14, y: 43, text: n.subtitle }),
      );
    } else {
      const extra = n.kind === 'service' || n.kind === 'gateway' ? plural(n.endpointCount ?? 0, 'endpoint', 'endpoints') : '';
      g.append(
        s('rect', { class: 'strip', x: 0, y: 0, width: 6, height: p.h, rx: 3, style: { fill: color } }),
        s('text', { class: 't1', x: 18, y: 28, text: `${KIND_ICON[n.kind] ?? ''} ${n.label}` }),
        s('text', { class: 't2', x: 18, y: 47, text: trunc(n.subtitle || '', 30) }),
        s('text', { class: 't3', x: 18, y: 68, text: [nodePortsText(n), extra].filter(Boolean).join(' · ') }),
      );
    }
    return g;
  }

  function related() {
    const sel = state.selected;
    if (!sel) return null;
    const set = new Set();
    if (sel.type === 'node') {
      set.add(sel.id);
      for (const e of M.edges) {
        if (e.kind === 'startup' && !state.showStartup) continue;
        if (e.from === sel.id) set.add(e.to);
        if (e.to === sel.id) set.add(e.from);
      }
      for (const n of M.nodes) if (n.parent === sel.id) set.add(n.id);
    } else {
      const e = M.edges.find((x) => x.id === sel.id);
      if (e) { set.add(e.from); set.add(e.to); }
    }
    for (const n of M.nodes) if (n.parent && set.has(n.id)) set.add(n.parent);
    return set;
  }

  function lockLabel(e) {
    if (e.kind !== 'proxy' || e.from !== 'gateway') return e.label;
    const icon = e.auth === 'protected' ? '🔒' : e.auth === 'public' ? '🔓' : '🔒/🔓';
    return `${icon} ${e.label}`;
  }

  function drawSystem(svg) {
    const { pos, bounds, nodes } = computeLayout();
    svg.replaceChildren();
    const vp = s('g', { id: 'vp' });
    svg.append(vp);
    const rel = related();

    const edges = M.edges.filter((e) => {
      if (e.kind === 'startup' && !state.showStartup) return false;
      if (state.hideDev && e.devOnly) return false;
      return pos[e.from] && pos[e.to];
    });
    const edgeLayer = s('g', {});
    const labels = [];
    for (const e of edges) {
      const { d, mid } = bezier(pos[e.from], pos[e.to], e, bounds);
      const selected = state.selected?.type === 'edge' && state.selected.id === e.id;
      const sel = state.selected;
      const dim = Boolean(sel) && !(selected || (sel.type === 'node' && (e.from === sel.id || e.to === sel.id)));
      const g = s('g', {
        class: `edge e-${e.kind}${e.devOnly ? ' dev' : ''}${e.kind === 'startup' ? ' startup' : ''}${selected ? ' selected' : ''}${dim ? ' dim' : ''}`,
        'data-id': e.id,
        onclick: (ev) => { ev.stopPropagation(); select('edge', e.id); },
      }, s('path', { class: `line k-${e.kind}`, d, 'marker-end': `url(#arrow-${e.kind})` }), s('path', { class: 'hit', d }));
      edgeLayer.append(g);
      if (e.label && e.kind !== 'startup') labels.push({ g, mid, text: lockLabel(e), kind: e.kind });
    }

    const defs = s('defs', {});
    for (const kind of ['https', 'proxy', 'sql', 'redis', 'http', 'startup', 'trust']) {
      defs.append(
        s('marker', { id: `arrow-${kind}`, viewBox: '0 0 10 10', refX: 9, refY: 5, markerWidth: 7, markerHeight: 7, orient: 'auto-start-reverse' },
          s('path', { d: 'M0 0 L10 5 L0 10 z', class: `k-${kind}`, style: { fill: 'currentColor', stroke: 'none' } })),
      );
    }
    vp.append(defs);

    // Grupos primero (quedan al fondo), luego aristas, luego nodos.
    const groups = nodes.filter((n) => nodes.some((c) => c.parent === n.id));
    for (const n of groups) vp.append(wrapDim(drawNode(pos[n.id]), rel, n.id));
    vp.append(edgeLayer);
    for (const n of nodes.filter((x) => !groups.includes(x))) vp.append(wrapDim(drawNode(pos[n.id]), rel, n.id));

    for (const l of labels) {
      const t = s('text', { x: l.mid[0], y: l.mid[1] + 4, 'text-anchor': 'middle', text: trunc(l.text, 34) });
      l.g.append(t);
      const bb = t.getBBox ? safeBBox(t) : null;
      if (bb) l.g.insertBefore(s('rect', { class: 'lbl', x: bb.x - 5, y: bb.y - 2, width: bb.width + 10, height: bb.height + 4, rx: 6 }), t);
    }

    applyViewport(vp);
    return { vp, bounds };
  }

  function safeBBox(el) {
    try { return el.getBBox(); } catch { return null; }
  }

  function wrapDim(g, rel, id) {
    if (rel && !rel.has(id)) g.classList.add('dim');
    return g;
  }

  function applyViewport(vp) {
    vp.setAttribute('transform', `translate(${viewport.x} ${viewport.y}) scale(${viewport.k})`);
  }

  function fitView(svg, bounds) {
    const r = svg.getBoundingClientRect();
    if (!r.width || !r.height) return;
    const k = Math.min(1.15, (r.width - 40) / bounds.w, (r.height - 40) / bounds.h);
    viewport = { k, x: (r.width - bounds.w * k) / 2, y: (r.height - bounds.h * k) / 2 };
  }

  function viewSystem() {
    const canvas = h('div', { class: 'canvas' });
    const svg = s('svg', { role: 'img', 'aria-label': 'Diagrama de contenedores de la arquitectura' });
    const panel = h('aside', { class: 'panel', 'aria-label': 'Detalle', 'aria-live': 'polite' });
    const root = h('div', { class: 'system' }, canvas, panel);
    let bounds = { w: 1, h: 1 };

    const redraw = () => {
      const out = drawSystem(svg);
      bounds = out.bounds;
      renderPanel(panel);
    };
    state.redraw = redraw;

    const zoomBy = (factor, cx, cy) => {
      const r = svg.getBoundingClientRect();
      const px = cx ?? r.width / 2, py = cy ?? r.height / 2;
      const k = Math.min(3, Math.max(0.25, viewport.k * factor));
      viewport.x = px - ((px - viewport.x) / viewport.k) * k;
      viewport.y = py - ((py - viewport.y) / viewport.k) * k;
      viewport.k = k;
      applyViewport($('#vp', svg));
    };

    svg.addEventListener('wheel', (e) => {
      e.preventDefault();
      const r = svg.getBoundingClientRect();
      zoomBy(e.deltaY < 0 ? 1.1 : 1 / 1.1, e.clientX - r.left, e.clientY - r.top);
    }, { passive: false });

    let drag = null;
    svg.addEventListener('pointerdown', (e) => {
      if (e.target !== svg) return;
      drag = { x: e.clientX, y: e.clientY, vx: viewport.x, vy: viewport.y, moved: false };
      svg.setPointerCapture(e.pointerId);
      svg.classList.add('dragging');
    });
    svg.addEventListener('pointermove', (e) => {
      if (!drag) return;
      const dx = e.clientX - drag.x, dy = e.clientY - drag.y;
      if (Math.abs(dx) + Math.abs(dy) > 3) drag.moved = true;
      viewport.x = drag.vx + dx;
      viewport.y = drag.vy + dy;
      applyViewport($('#vp', svg));
    });
    const end = () => {
      if (drag && !drag.moved && state.selected) select(null);
      drag = null;
      svg.classList.remove('dragging');
    };
    svg.addEventListener('pointerup', end);
    svg.addEventListener('pointercancel', end);

    const check = (label, key) =>
      h('label', {}, h('input', { type: 'checkbox', checked: state[key] || null, onchange: (e) => { state[key] = e.target.checked; redraw(); } }), label);
    const toolbar = h('div', { class: 'toolbar', role: 'group', 'aria-label': 'Opciones del diagrama' },
      check('Mostrar orden de arranque', 'showStartup'),
      check('Ocultar solo-desarrollo', 'hideDev'),
      h('div', { class: 'zoom' },
        h('button', { class: 'btn small', type: 'button', 'aria-label': 'Alejar', text: '−', onclick: () => zoomBy(1 / 1.2) }),
        h('button', { class: 'btn small', type: 'button', 'aria-label': 'Acercar', text: '+', onclick: () => zoomBy(1.2) }),
        h('button', { class: 'btn small', type: 'button', text: 'Ajustar', onclick: () => { fitView(svg, bounds); applyViewport($('#vp', svg)); } })),
    );
    const legendRow = (kind, text, dashed) =>
      h('div', {}, h('i', { class: `k-${kind}`, style: { borderTopColor: 'currentColor', borderTopStyle: dashed ? 'dashed' : 'solid' } }), text);
    const legend = h('div', { class: 'legend', 'aria-label': 'Leyenda' },
      legendRow('https', 'Tráfico de la app'), legendRow('proxy', 'Proxy (🔒 token · 🔓 público)'),
      legendRow('sql', 'Base de datos'), legendRow('redis', 'Redis (R lee · W escribe)'),
      legendRow('trust', 'Secreto JWT compartido', true), legendRow('https', 'Solo desarrollo', true));

    canvas.append(svg, toolbar, legend);
    state.afterMount = () => {
      redraw();
      if (needsFit) { fitView(svg, bounds); needsFit = false; applyViewport($('#vp', svg)); }
    };
    return root;
  }

  function select(type, id) {
    state.selected = type ? { type, id } : null;
    state.redraw?.();
  }

  /* ----- Panel lateral ----- */
  function renderPanel(panel) {
    panel.replaceChildren();
    const sel = state.selected;
    if (!sel) {
      const dbTables = M.databases.reduce((n, d) => n + d.tables.length, 0);
      put(panel, 
        h('h2', { text: 'Tu plataforma de un vistazo' }),
        h('p', { class: 'hint', text: 'Haz clic en un componente o en una conexión para ver su detalle. Arrastra el fondo para moverte y usa la rueda para acercar.' }),
        h('h3', { text: 'Resumen' }),
        h('dl', { class: 'kv' },
          h('dt', { text: 'Contenedores' }), h('dd', { text: String(M.nodes.filter((n) => n.kind !== 'database' && n.kind !== 'client').length) }),
          h('dt', { text: 'Endpoints' }), h('dd', { text: String(M.endpoints.length) }),
          h('dt', { text: 'Bases' }), h('dd', { text: `${M.databases.length} (${dbTables} tablas)` }),
          h('dt', { text: 'Flujos' }), h('dd', { text: String(M.flows.length) })),
        h('h3', { text: 'Por dónde entra una petición' }),
        h('ol', {}, M.pipeline.map((p) => h('li', { text: p.text }))),
      );
      return;
    }
    if (sel.type === 'edge') return panelEdge(panel, M.edges.find((e) => e.id === sel.id));
    return panelNode(panel, nodeById[sel.id]);
  }

  const nodeLink = (id) => {
    const n = nodeById[id];
    return h('button', { class: 'linkish', type: 'button', text: n ? nameOf(n) : id, onclick: () => select('node', id) });
  };

  function panelEdge(panel, e) {
    if (!e) return;
    put(panel, 
      h('h2', {}, nodeLink(e.from), ' → ', nodeLink(e.to)),
      h('p', {}, h('span', { class: 'badge', text: EDGE_NAME[e.kind] ?? e.kind }), ' ', e.devOnly ? h('span', { class: 'badge dev', text: 'solo desarrollo' }) : null),
      e.label ? h('p', { class: 'mono', text: e.label }) : null,
      h('h3', { text: 'Detalle' }),
      h('ul', { class: 'list' }, e.details.map((d) => h('li', { text: d }))),
    );
    if (e.routes?.length) {
      const rows = M.routes.filter((r) => r.targetHost === e.to);
      put(panel, 
        h('h3', { text: 'Rutas del gateway' }),
        h('ul', { class: 'list' }, rows.map((r) => h('li', {},
          h('span', { class: `badge ${r.protected ? 'jwt' : 'public'}`, text: r.protected ? 'JWT' : 'público' }), ' ',
          h('span', { class: 'mono', text: r.prefixes.join('  ') }), r.note ? h('div', { class: 'muted', text: r.note }) : null))),
        h('button', { class: 'btn small', type: 'button', text: 'Ver endpoints', onclick: () => go('api', { svc: e.to, q: '', access: '' }) }),
      );
    }
  }

  function panelNode(panel, n) {
    if (!n) return;
    const kindBadge = h('span', { class: 'badge', text: `${KIND_ICON[n.kind] ?? ''} ${KIND_NAME[n.kind] ?? n.kind}` });
    put(panel, 
      h('h2', { text: n.label }),
      h('p', {}, kindBadge, ' ', n.devOnly ? h('span', { class: 'badge dev', text: 'solo desarrollo' }) : null, ' ',
        n.exposedToHost ? h('span', { class: 'badge internal', text: 'expuesto al host' }) : null),
      h('p', { text: n.description }),
    );

    const kv = [];
    if (n.subtitle && n.kind !== 'database') kv.push(['Origen', n.subtitle]);
    if (n.internalPort) kv.push(['Puerto interno', n.internalPort]);
    if (n.ports?.length) kv.push(['Puertos publicados', n.ports.map((p) => `${p.host}→${p.container}${p.devOnly ? ' (dev)' : ''}`).join(', ')]);
    if (n.kind === 'service' || n.kind === 'gateway') kv.push(['Healthcheck', n.healthcheck ? 'sí' : 'no declarado']);
    if (n.owner) kv.push(['Servicio dueño', n.owner]);
    if (kv.length) put(panel, h('dl', { class: 'kv' }, kv.map(([k, v]) => [h('dt', { text: k }), h('dd', { text: String(v) })])));

    if (n.dependsOn?.length) put(panel, h('h3', { text: 'Arranca después de' }), h('p', {}, n.dependsOn.map((d, i) => [i ? ', ' : '', nodeLink(d)])));

    const conns = M.edges.filter((e) => e.kind !== 'startup' && (e.from === n.id || e.to === n.id));
    if (conns.length) {
      put(panel, 
        h('h3', { text: 'Conexiones' }),
        h('ul', { class: 'list' }, conns.map((e) => {
          const out = e.from === n.id;
          return h('li', {},
            out ? '→ ' : '← ', nodeLink(out ? e.to : e.from), ' ',
            h('span', { class: 'muted', text: EDGE_NAME[e.kind] ?? e.kind }), ' ',
            h('button', { class: 'linkish', type: 'button', text: 'ver', onclick: () => select('edge', e.id) }));
        })),
      );
    }

    if (n.endpointCount > 0) {
      put(panel, h('h3', { text: 'API' }),
        h('button', { class: 'btn small', type: 'button', text: `Ver ${plural(n.endpointCount, 'endpoint', 'endpoints')}`, onclick: () => go('api', { svc: n.id, q: '', access: '' }) }));
    }

    if (n.kind === 'database') {
      const db = M.databases.find((d) => `db:${d.id}` === n.id);
      if (db) {
        put(panel, 
          h('h3', { text: `Tablas (${db.tables.length})` }),
          h('ul', { class: 'list' }, db.tables.map((t) => h('li', {}, h('button', { class: 'linkish mono', type: 'button', text: t.name, onclick: () => go('data', { db: db.id, tq: t.name }) })))),
        );
      }
    }
    if (n.kind === 'postgres') {
      put(panel, h('h3', { text: 'Bases de datos' }), h('ul', { class: 'list' }, M.nodes.filter((x) => x.parent === n.id).map((x) => h('li', {}, nodeLink(x.id), ' ', h('span', { class: 'muted', text: x.subtitle })))));
    }
    if (n.kind === 'redis') {
      put(panel, h('h3', { text: 'Quién lo usa' }),
        h('ul', { class: 'list' }, M.redis.map((r) => h('li', {}, nodeLink(r.service), ' ', h('code', { text: r.prefix }), ' · ', r.access, h('div', { class: 'muted', text: r.purpose })))));
    }
    if (n.volumes?.length) {
      put(panel, h('h3', { text: 'Volúmenes' }), h('ul', { class: 'list' }, n.volumes.map((v) => h('li', {}, h('code', { text: v.source }), ' → ', h('code', { text: v.target }), v.readOnly ? ' (solo lectura)' : '', v.named ? ' · persistente' : ''))));
    }
    if (n.env?.length) {
      put(panel, h('h3', { text: 'Variables de entorno' }),
        h('details', {}, h('summary', { text: `${n.env.length} variables (secretos ocultos)` }),
          h('dl', { class: 'kv' }, n.env.map((v) => [h('dt', { class: 'mono', text: v.key }), h('dd', { class: 'mono', text: v.value })]))));
    }
  }

  /* ------------------------------------------------------------------ */
  /* Vista: API y rutas                                                   */
  /* ------------------------------------------------------------------ */
  function accessOf(e) {
    if (!e.reachable) return { k: 'internal', t: 'Solo interno' };
    if (e.protected) return { k: 'jwt', t: `JWT en gateway${e.serviceGuard ? ` + ${e.serviceGuard}` : ''}` };
    if (e.serviceGuard) return { k: 'jwt', t: `Guard del servicio (${e.serviceGuard})` };
    return { k: 'public', t: 'Público' };
  }

  function viewApi() {
    const services = [...new Set(M.endpoints.map((e) => e.service))];
    const tbody = h('tbody', {});
    const count = h('span', { class: 'muted' });

    const fill = () => {
      const q = state.q.trim().toLowerCase();
      const rows = M.endpoints.filter((e) => {
        const a = accessOf(e);
        if (state.svc && e.service !== state.svc) return false;
        if (state.access && a.k !== state.access) return false;
        return !q || `${e.method} ${e.path} ${e.publicPath ?? ''} ${e.doc} ${e.handler} ${e.controller}`.toLowerCase().includes(q);
      });
      tbody.replaceChildren();
      let last = null;
      for (const e of rows) {
        if (e.service !== last) {
          last = e.service;
          tbody.append(h('tr', { class: 'svc-head' }, h('td', { colspan: 5 }, nodeById[e.service]?.label ?? e.service)));
        }
        const a = accessOf(e);
        tbody.append(h('tr', {},
          h('td', {}, h('span', { class: `badge m-${e.method}`, text: e.method })),
          h('td', {}, h('code', { text: e.publicPath ?? e.path }), e.publicPath ? null : h('div', { class: 'muted', text: e.path })),
          h('td', {}, h('span', { class: `badge ${a.k}`, text: a.t }), e.usesProfile ? h('div', { class: 'muted', text: 'usa x-profile-id' }) : null),
          h('td', { text: e.doc || '—' }),
          h('td', {}, h('code', { class: 'muted', text: `${e.controller}.${e.handler}` }))));
      }
      if (!rows.length) tbody.append(h('tr', {}, h('td', { colspan: 5, class: 'muted', text: 'Ningún endpoint coincide con el filtro.' })));
      count.textContent = `${rows.length} de ${M.endpoints.length}`;
    };

    const search = h('input', { type: 'search', placeholder: 'Buscar ruta, método o descripción…', 'aria-label': 'Buscar endpoints', value: state.q, oninput: (e) => { state.q = e.target.value; fill(); } });
    const svcSel = h('select', { 'aria-label': 'Filtrar por servicio', onchange: (e) => { state.svc = e.target.value; fill(); } },
      h('option', { value: '', text: 'Todos los servicios' }),
      services.map((sv) => h('option', { value: sv, text: nodeById[sv]?.label ?? sv, selected: state.svc === sv || null })));
    const accSel = h('select', { 'aria-label': 'Filtrar por acceso', onchange: (e) => { state.access = e.target.value; fill(); } },
      [['', 'Cualquier acceso'], ['public', 'Público'], ['jwt', 'Con token'], ['internal', 'Solo interno']].map(([v, t]) => h('option', { value: v, text: t, selected: state.access === v || null })));

    const page = h('div', { class: 'page' }, h('div', { class: 'page-inner' },
      h('section', { class: 'card' },
        h('h2', { text: 'Pipeline del gateway' }),
        h('p', { class: 'muted', text: 'Cada petición que llega al gateway pasa por estos pasos, en orden (leído de backend/gateway/src/main.ts).' }),
        h('ol', {}, M.pipeline.map((p) => h('li', { text: p.text })))),
      h('section', { class: 'card' },
        h('h2', { text: 'Rutas del gateway' }),
        h('p', { class: 'muted', text: `Desde fuera todo entra por nginx bajo ${edgePrefix()}. El gateway decide a qué servicio va cada prefijo y si exige token.` }),
        h('table', {},
          h('thead', {}, h('tr', {}, ['Servicio', 'Prefijos', 'Acceso', 'Nota'].map((t) => h('th', { text: t })))),
          h('tbody', {}, M.routes.map((r) => h('tr', {},
            h('td', {}, nodeLink2(r.targetHost), h('div', { class: 'muted', text: r.name })),
            h('td', {}, r.prefixes.map((p) => h('div', {}, h('code', { text: p })))),
            h('td', {}, h('span', { class: `badge ${r.protected ? 'jwt' : 'public'}`, text: r.protected ? 'Requiere JWT' : 'Público' })),
            h('td', { class: 'muted', text: r.note || '' })))))),
      h('section', { class: 'card' },
        h('div', { class: 'row' }, h('h2', { text: 'Endpoints' }), count),
        h('div', { class: 'row', style: { margin: '8px 0 12px' } }, search, svcSel, accSel),
        h('table', {},
          h('thead', {}, h('tr', {}, ['Método', 'Ruta pública', 'Acceso', 'Qué hace', 'Código'].map((t) => h('th', { text: t })))),
          tbody))));
    fill();
    return page;
  }
  const edgePrefix = () =>
    (M.nginx.flatMap((sv) => sv.locations).find((l) => l.upstream === 'gateway')?.path ?? '/').replace(/\/$/, '') || '/';
  const nodeLink2 = (id) => h('button', { class: 'linkish', type: 'button', text: nodeById[id]?.label ?? id, onclick: () => go('system', { selected: { type: 'node', id } }) });

  /* ------------------------------------------------------------------ */
  /* Vista: Datos                                                         */
  /* ------------------------------------------------------------------ */
  function gotoTable(dbId, table) {
    state.db = dbId;
    state.tq = '';
    go('data');
    requestAnimationFrame(() => {
      const el = document.getElementById(`tbl-${dbId}-${table}`);
      if (!el) return;
      el.scrollIntoView({ behavior: 'smooth', block: 'center' });
      el.classList.add('flash');
      setTimeout(() => el.classList.remove('flash'), 1600);
    });
  }

  function viewData() {
    if (!M.databases.length) return h('div', { class: 'page' }, h('p', { class: 'muted', text: 'No se encontraron bases de datos.' }));
    const db = M.databases.find((d) => d.id === state.db) ?? M.databases[0];
    const grid = h('div', { class: 'tables' });

    const fillGrid = () => {
      const q = state.tq.trim().toLowerCase();
      grid.replaceChildren();
      for (const t of db.tables) {
        if (q && !t.name.includes(q) && !t.columns.some((c) => c.name.includes(q))) continue;
        const fkOf = Object.fromEntries(t.fks.map((f) => [f.column, f]));
        grid.append(h('article', { class: 'tbl', id: `tbl-${db.id}-${t.name}` },
          h('header', {},
            h('strong', { text: t.name }),
            h('span', { class: 'row' },
              db.orm === 'TypeORM' && !t.hasEntity ? h('span', { class: 'badge dev', title: 'Existe en migraciones pero no tiene entidad TypeORM', text: 'sin entidad' }) : null,
              h('span', { class: 'badge', text: `${t.columns.length} col · ${t.fks.length} FK` }))),
          h('ul', { class: 'cols' }, t.columns.map((c) => {
            const fk = fkOf[c.name];
            const enumVals = db.enums.find((e) => e.name === c.type)?.values;
            return h('li', {},
              h('span', { class: c.pk ? 'pk' : fk ? 'fkm' : '', title: c.pk ? 'Llave primaria' : fk ? 'Llave foránea' : '', text: c.pk ? 'PK' : fk ? 'FK' : '' }),
              h('span', {}, h('span', { text: c.name }), c.nullable ? h('span', { class: 'muted', title: 'Admite NULL', text: ' ?' }) : null),
              h('span', { class: 'type', title: enumVals ? `enum: ${enumVals.join(' | ')}` : '', text: c.type }),
              fk ? h('span', { class: 'fk' }, '↳ ', h('button', { class: 'linkish mono', type: 'button', text: `${fk.refTable}.${fk.refColumn}`, onclick: () => gotoTable(db.id, fk.refTable) })) : null);
          })),
          t.usedBy?.length ? h('footer', { class: 'used' },
            h('span', { class: 'muted', text: 'Lo usan: ' }),
            t.usedBy.map((u) => h('span', { class: 'used-item' }, h('code', { text: u.class }), ' ', h('span', { class: 'ops', title: 'C crea · R lee · U actualiza · D borra', text: u.ops.join('') })))) : null));
      }
      if (!grid.children.length) grid.append(h('p', { class: 'muted', text: 'Ninguna tabla coincide.' }));
    };

    const logical = M.logicalRefs.filter((r) => r.from.startsWith(`${db.id}.`) || r.to.startsWith(`${db.id}.`));
    const page = h('div', { class: 'page' }, h('div', { class: 'page-inner' },
      h('div', { class: 'flow-pick', role: 'group', 'aria-label': 'Base de datos' }, M.databases.map((d) =>
        h('button', { type: 'button', 'aria-pressed': String(d.id === db.id), text: `🗄️ ${d.id}`, onclick: () => { state.db = d.id; state.tq = ''; render(); } }))),
      h('section', { class: 'card' },
        h('h2', { text: db.id }),
        h('dl', { class: 'kv' },
          h('dt', { text: 'Servicio' }), h('dd', {}, nodeLink2(db.service)),
          h('dt', { text: 'ORM' }), h('dd', { text: db.orm }),
          h('dt', { text: 'Conexión' }), h('dd', { class: 'mono', text: `${db.envKey} → ${db.host}/${db.id}` }),
          h('dt', { text: 'Tablas' }), h('dd', { text: String(db.tables.length) }),
          h('dt', { text: 'Migraciones' }), h('dd', { text: `${db.migrations.length}` })),
        h('details', { style: { marginTop: '10px' } }, h('summary', { text: 'Ver migraciones y enums' }),
          h('ul', { class: 'mono' }, db.migrations.map((m) => h('li', { text: m }))),
          db.enums.length ? h('ul', {}, db.enums.map((e) => h('li', {}, h('code', { text: e.name }), ': ', e.values.join(' | ')))) : null),
        logical.length ? h('div', {},
          h('h3', { style: { margin: '14px 0 6px' }, text: 'Referencias lógicas (sin FK entre bases)' }),
          h('ul', { class: 'list' }, logical.map((r) => h('li', {}, h('code', { text: r.from }), ' → ', h('code', { text: r.to }), h('div', { class: 'muted', text: r.note }))))) : null),
      h('input', { type: 'search', placeholder: 'Filtrar tablas o columnas…', 'aria-label': 'Filtrar tablas', value: state.tq, oninput: (e) => { state.tq = e.target.value; fillGrid(); } }),
      grid));
    fillGrid();
    return page;
  }

  /* ------------------------------------------------------------------ */
  /* Vista: Flujos (diagrama de secuencia)                                */
  /* ------------------------------------------------------------------ */
  function wrapText(text, max) {
    const words = text.split(' ');
    const lines = [];
    let cur = '';
    for (const w of words) {
      if ((cur + ' ' + w).trim().length > max && cur) { lines.push(cur); cur = w; } else cur = `${cur} ${w}`.trim();
    }
    if (cur) lines.push(cur);
    return lines.slice(0, 3);
  }

  function sequenceSvg(flow) {
    const n = flow.participants.length;
    const colW = 200, padX = 24, top = 20, boxH = 46, stepH = 66, start = top + boxH + 44;
    const width = padX * 2 + colW * n;
    const height = start + flow.steps.length * stepH + 24;
    const cx = (id) => padX + colW * flow.participants.indexOf(id) + colW / 2;
    const svg = s('svg', { viewBox: `0 0 ${width} ${height}`, width, height, role: 'img', 'aria-label': `Diagrama de secuencia: ${flow.title}` });

    for (const id of flow.participants) {
      const node = nodeById[id];
      const x = cx(id);
      svg.append(
        s('line', { class: 'life', x1: x, x2: x, y1: top + boxH, y2: height - 10 }),
        s('g', { class: 'actor' },
          s('rect', { x: x - 84, y: top, width: 168, height: boxH, rx: 12, style: { stroke: kindVar(node.kind) } }),
          s('text', { x, y: top + 28, 'text-anchor': 'middle', text: `${KIND_ICON[node.kind] ?? ''} ${nameOf(node)}` })),
      );
    }

    flow.steps.forEach((st, i) => {
      const y = start + i * stepH;
      const xs = cx(st.from), xe = cx(st.to);
      if (st.from === st.to) {
        const lines = wrapText(st.label, 26);
        svg.append(s('g', { class: 'note' },
          s('rect', { x: xs + 12, y: y - 16, width: 200, height: 14 + lines.length * 14 + 8, rx: 8 }),
          lines.map((l, li) => s('text', { x: xs + 22, y: y + li * 14, text: l }))));
        svg.append(s('g', { class: 'num' }, s('circle', { cx: xs, cy: y - 4, r: 10 }), s('text', { x: xs, y: y, 'text-anchor': 'middle', text: String(i + 1) })));
        return;
      }
      const dir = xe > xs ? 1 : -1;
      const lines = wrapText(st.label, Math.max(14, Math.floor((Math.abs(xe - xs) - 20) / 6.4)));
      svg.append(s('g', { class: `arrow${st.dashed ? ' dashed' : ''}` },
        s('line', { x1: xs + dir * 12, x2: xe - dir * 9, y1: y, y2: y }),
        s('polygon', { points: `${xe},${y} ${xe - dir * 10},${y - 5} ${xe - dir * 10},${y + 5}` })));
      lines.forEach((l, li) => svg.append(s('text', { x: (xs + xe) / 2 + dir * 6, y: y - 10 - (lines.length - 1 - li) * 14, 'text-anchor': 'middle', text: l })));
      svg.append(s('g', { class: 'num' }, s('circle', { cx: xs, cy: y, r: 10 }), s('text', { x: xs, y: y + 4, 'text-anchor': 'middle', text: String(i + 1) })));
    });
    return svg;
  }

  function viewFlows() {
    if (!M.flows.length) return h('div', { class: 'page' }, h('p', { class: 'muted', text: 'No hay flujos definidos en curated.json.' }));
    const flow = M.flows.find((f) => f.id === state.flow) ?? M.flows[0];
    return h('div', { class: 'page' }, h('div', { class: 'page-inner' },
      h('div', { class: 'flow-pick', role: 'group', 'aria-label': 'Flujo' }, M.flows.map((f) =>
        h('button', { type: 'button', 'aria-pressed': String(f.id === flow.id), text: f.title, onclick: () => { state.flow = f.id; render(); } }))),
      h('section', { class: 'card' }, h('h2', { text: flow.title }), h('p', { class: 'muted', text: flow.summary })),
      h('div', { class: 'seq' }, sequenceSvg(flow)),
      h('section', { class: 'card' },
        h('h2', { text: 'Paso a paso' }),
        h('ol', { class: 'steps' }, flow.steps.map((st) => h('li', {},
          h('div', {},
            h('strong', { text: st.label }),
            h('div', { class: 'muted' }, `${nameOf(nodeById[st.from])} → ${nameOf(nodeById[st.to])}`),
            st.detail ? h('div', { text: st.detail }) : null,
            st.ref ? h('div', {}, h('span', { class: 'badge', text: `Endpoint: ${st.ref}` })) : null))))),
      h('p', { class: 'muted', text: 'Los flujos viven en tools/arch-map/curated.json. El generador avisa si un endpoint o un nodo que mencionan deja de existir.' })));
  }

  /* ------------------------------------------------------------------ */
  /* Render principal                                                     */
  /* ------------------------------------------------------------------ */
  const VIEWS = { system: viewSystem, api: viewApi, data: viewData, flows: viewFlows };

  /*__VIEWS__*/

  function render() {
    renderChrome();
    const view = $('#view');
    state.afterMount = null;
    const body = (VIEWS[state.tab] ?? viewSystem)();
    view.replaceChildren(body);
    state.afterMount?.();
  }

  initTheme();
  // Gancho de depuración/pruebas (no afecta al uso normal).
  window.__arch = { state, render, go, select, VIEWS };
  addEventListener('hashchange', () => {
    const t = location.hash.slice(1);
    if (TABS.some((x) => x.id === t) && t !== state.tab) { state.tab = t; render(); }
  });
  addEventListener('resize', () => { if (state.tab === 'system') needsFit = false; });
  render();
})();
