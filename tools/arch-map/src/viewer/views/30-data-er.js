/* ---------- Vista: Datos — diagrama ER (ingeniería inversa de la BD) ---------- */
state.dmode = 'er';
state.erAll = false;
state.erSel = null;
const viewDataCards = viewData;

const ER = { W: 264, ROW: 20, HEAD: 34, GAPX: 140, GAPY: 30, PAD: 8 };

function erVisibleCols(db, t) {
  if (state.erAll) return t.columns;
  const fkCols = new Set(t.fks.map((f) => f.column));
  const logical = new Set(M.logicalRefs.flatMap((r) => [r.from, r.to]));
  return t.columns.filter((c) => c.pk || fkCols.has(c.name) || logical.has(`${db.id}.${t.name}.${c.name}`));
}

function layoutEr(db) {
  const names = db.tables.map((t) => t.name);
  const layer = Object.fromEntries(names.map((n) => [n, 0]));
  for (let i = 0; i < names.length + 1; i++) {
    let changed = false;
    for (const t of db.tables) {
      for (const f of t.fks) {
        if (f.refTable === t.name || layer[f.refTable] === undefined) continue;
        if (layer[t.name] < layer[f.refTable] + 1) { layer[t.name] = layer[f.refTable] + 1; changed = true; }
      }
    }
    if (!changed) break;
  }
  const cols = {};
  for (const t of db.tables) (cols[layer[t.name]] ??= []).push(t);
  const keys = Object.keys(cols).map(Number).sort((a, b) => a - b);
  const order = {};
  keys.forEach((k) => { cols[k].sort((a, b) => a.name.localeCompare(b.name)); cols[k].forEach((t, i) => { order[t.name] = i; }); });
  for (let pass = 0; pass < 2; pass++) {
    for (const k of keys.slice(1)) {
      const bary = (t) => {
        const refs = t.fks.map((f) => order[f.refTable]).filter((x) => x !== undefined);
        return refs.length ? refs.reduce((a, b) => a + b, 0) / refs.length : order[t.name];
      };
      cols[k].sort((a, b) => bary(a) - bary(b));
      cols[k].forEach((t, i) => { order[t.name] = i; });
    }
  }

  const heightOf = (t) => {
    const vis = erVisibleCols(db, t);
    const hidden = t.columns.length - vis.length;
    return ER.HEAD + vis.length * ER.ROW + (hidden > 0 ? 20 : 0) + ER.PAD;
  };
  const colHeights = keys.map((k) => cols[k].reduce((a, t) => a + heightOf(t), 0) + ER.GAPY * (cols[k].length - 1));
  const maxH = Math.max(...colHeights, 1);
  const boxes = {};
  keys.forEach((k, ci) => {
    let y = (maxH - colHeights[ci]) / 2;
    for (const t of cols[k]) {
      const vis = erVisibleCols(db, t);
      const hgt = heightOf(t);
      boxes[t.name] = {
        x: ci * (ER.W + ER.GAPX), y, w: ER.W, h: hgt, table: t, layer: ci,
        rows: vis.map((c, i) => ({ col: c, y: y + ER.HEAD + i * ER.ROW + ER.ROW / 2 })),
        hidden: t.columns.length - vis.length,
      };
      y += hgt + ER.GAPY;
    }
  });
  const rels = [];
  for (const t of db.tables) {
    for (const f of t.fks) if (boxes[f.refTable]) rels.push({ child: t.name, parent: f.refTable, col: f.column, refCol: f.refColumn });
  }
  return { boxes, rels, width: keys.length * (ER.W + ER.GAPX) - ER.GAPX, height: maxH };
}

function rowY(box, colName) {
  return box.rows.find((r) => r.col.name === colName)?.y ?? box.y + ER.HEAD / 2;
}

function relPath(c, p, rel) {
  const y1 = rowY(c, rel.col), y2 = rowY(p, rel.refCol);
  if (p.layer < c.layer) {
    const x1 = c.x, x2 = p.x + p.w;
    const dx = Math.max(40, (x1 - x2) / 2);
    return `M${x1} ${y1} C${x1 - dx} ${y1} ${x2 + dx} ${y2} ${x2} ${y2}`;
  }
  const x = c.x + c.w; // misma capa o autorreferencia: rodea por la derecha
  const out = 60 + Math.abs(y1 - y2) / 4;
  return `M${x} ${y1} C${x + out} ${y1} ${p.x + p.w + out} ${y2} ${p.x + p.w} ${y2}`;
}

function viewEr() {
  const dbIds = M.databases.map((d) => d.id);
  if (state.db !== 'all' && !dbIds.includes(state.db)) state.db = dbIds[0];
  const svg = s('svg', { role: 'img', 'aria-label': 'Diagrama entidad-relación' });
  const panel = h('aside', { class: 'panel', 'aria-label': 'Detalle de tabla', 'aria-live': 'polite' });
  const pz = makePanZoom(svg, `er:${state.db}`, () => { state.erSel = null; redraw(); });

  const selKey = () => {
    if (!state.erSel) return null;
    return state.erSel.includes('.') ? state.erSel : `${state.db === 'all' ? dbIds.find((id) => M.databases.find((d) => d.id === id).tables.some((t) => t.name === state.erSel)) : state.db}.${state.erSel}`;
  };

  const redraw = () => {
    svg.replaceChildren();
    const vp = s('g', {});
    svg.append(vp);
    const defs = s('defs', {});
    for (const [id, color] of [['er-a', 'var(--accent)'], ['er-l', 'var(--k-trust)']]) {
      defs.append(s('marker', { id, viewBox: '0 0 10 10', refX: 9, refY: 5, markerWidth: 8, markerHeight: 8, orient: 'auto-start-reverse' },
        s('path', { d: 'M0 0 L10 5 L0 10 z', style: { fill: color } })));
    }
    vp.append(defs);

    const dbs = state.db === 'all' ? M.databases : M.databases.filter((d) => d.id === state.db);
    const key = selKey();
    const placed = {}; // `${db}.${table}` -> caja con coordenadas absolutas
    let offsetY = 0;
    let totalW = 0;
    const GROUP_PAD = 34;

    // Primero calculamos las cajas; luego dibujamos relaciones y tablas.
    const layouts = dbs.map((db) => {
      const lay = layoutEr(db);
      const pad = state.db === 'all' ? GROUP_PAD : 0;
      const top = offsetY + (state.db === 'all' ? 44 : 0);
      for (const [name, b] of Object.entries(lay.boxes)) {
        b.x += pad;
        b.y += top;
        b.rows.forEach((r) => { r.y += top; });
        placed[`${db.id}.${name}`] = b;
      }
      const entry = { db, lay, top, pad, width: lay.width + pad * 2, height: lay.height };
      totalW = Math.max(totalW, entry.width);
      offsetY = top + lay.height + (state.db === 'all' ? 70 : 0);
      return entry;
    });

    // Conectividad para atenuar lo no relacionado.
    const related = new Set();
    if (key) {
      related.add(key);
      for (const { db, lay } of layouts) {
        for (const r of lay.rels) {
          if (`${db.id}.${r.child}` === key) related.add(`${db.id}.${r.parent}`);
          if (`${db.id}.${r.parent}` === key) related.add(`${db.id}.${r.child}`);
        }
      }
      for (const r of M.logicalRefs) {
        const a = r.from.split('.').slice(0, 2).join('.'), b = r.to.split('.').slice(0, 2).join('.');
        if (a === key) related.add(b);
        if (b === key) related.add(a);
      }
    }
    const dimmed = (k) => key && !related.has(k);

    for (const { db, lay, top, width } of layouts) {
      if (state.db === 'all') {
        vp.append(s('g', { class: 'er-group' },
          s('rect', { x: 0, y: top - 44, width: totalW, height: lay.height + 44 + 26, rx: 18 }),
          s('text', { x: 16, y: top - 18, text: `🗄️ ${db.id}  ·  ${db.service} · ${db.orm}` })));
      }
      for (const r of lay.rels) {
        const c = placed[`${db.id}.${r.child}`], p = placed[`${db.id}.${r.parent}`];
        const hit = !key || `${db.id}.${r.child}` === key || `${db.id}.${r.parent}` === key;
        vp.append(s('path', { class: 'er-rel', d: relPath(c, p, r), 'marker-end': 'url(#er-a)', opacity: hit ? 1 : 0.12 }));
      }
    }

    // Referencias lógicas entre bases (sin FK) — solo en la vista "Todas".
    if (state.db === 'all') {
      for (const r of M.logicalRefs) {
        const [fdb, ft, fc] = r.from.split('.');
        const [tdb, tt, tc] = r.to.split('.');
        const a = placed[`${fdb}.${ft}`], b = placed[`${tdb}.${tt}`];
        if (!a || !b) continue;
        const x1 = a.x + a.w, y1 = rowY(a, fc), x2 = b.x + b.w, y2 = rowY(b, tc);
        const out = 120;
        const d = `M${x1} ${y1} C${x1 + out} ${y1} ${x2 + out} ${y2} ${x2} ${y2}`;
        const hit = !key || `${fdb}.${ft}` === key || `${tdb}.${tt}` === key;
        vp.append(s('path', { class: 'er-rel logical', d, 'marker-end': 'url(#er-l)', opacity: hit ? 1 : 0.15 }));
        const t = s('text', { x: Math.max(x1, x2) + out * 0.75, y: (y1 + y2) / 2, 'text-anchor': 'start', style: { fill: 'var(--k-trust)', fontSize: '11px', fontWeight: 700 }, text: 'referencia lógica (sin FK)' });
        vp.append(t);
      }
    }

    for (const [k, b] of Object.entries(placed)) {
      const t = b.table;
      const fkCols = new Set(t.fks.map((f) => f.column));
      const logicalCols = new Set(M.logicalRefs.flatMap((r) => [r.from, r.to]));
      const g = s('g', {
        class: `er-t${key === k ? ' selected' : ''}${dimmed(k) ? ' dim' : ''}`, transform: `translate(${b.x} ${b.y})`, tabindex: 0, role: 'button',
        'aria-label': `Tabla ${t.name}`,
        onclick: (ev) => { ev.stopPropagation(); state.erSel = k; redraw(); },
        onkeydown: (ev) => { if (ev.key === 'Enter' || ev.key === ' ') { ev.preventDefault(); state.erSel = k; redraw(); } },
      },
      s('rect', { class: 'box', width: b.w, height: b.h, rx: 10 }),
      s('rect', { class: 'head', width: b.w, height: ER.HEAD, rx: 10 }),
      s('rect', { class: 'head', y: ER.HEAD - 10, width: b.w, height: 10 }),
      s('text', { class: 'tn', x: 12, y: 22, text: trunc(t.name, 26) }),
      s('text', { class: 'ct', x: b.w - 12, y: 22, 'text-anchor': 'end', text: `${t.columns.length} col` }));
      b.rows.forEach((r, i) => {
        const y = ER.HEAD + i * ER.ROW + 14;
        const isFk = fkCols.has(r.col.name);
        const isLogical = logicalCols.has(`${k}.${r.col.name}`);
        g.append(
          s('text', { class: r.col.pk ? 'key-pk' : 'key-fk', x: 10, y, text: r.col.pk ? 'PK' : isFk ? 'FK' : isLogical ? '⇢' : '' }),
          s('text', { class: 'cn', x: 34, y, text: trunc(r.col.name, 24) + (r.col.nullable ? ' ?' : '') }),
          s('text', { class: 'ct', x: b.w - 10, y, 'text-anchor': 'end', text: trunc(r.col.type, 14) }));
      });
      if (b.hidden > 0) g.append(s('text', { class: 'more', x: 12, y: b.h - 12, text: `+ ${b.hidden} columnas más (activa "Todas las columnas")` }));
      vp.append(g);
    }

    pz.setContent(vp, { w: Math.max(totalW, 1), h: Math.max(offsetY, 1) });
    renderErPanel(panel, placed, key);
  };

  const pick = h('div', { class: 'flow-pick', role: 'group', 'aria-label': 'Base de datos' },
    [...M.databases.map((d) => [d.id, `🗄️ ${d.id}`]), ['all', '🗂️ Todas (con referencias lógicas)']].map(([id, label]) =>
      h('button', { type: 'button', 'aria-pressed': String(state.db === id), text: label, onclick: () => { state.db = id; state.erSel = null; render(); } })));

  const toolbar = h('div', { class: 'toolbar' },
    h('label', {}, h('input', { type: 'checkbox', checked: state.erAll || null, onchange: (e) => { state.erAll = e.target.checked; redraw(); pz.fit(); } }), 'Todas las columnas'),
    zoomControls(pz));
  const legend = h('div', { class: 'legend', 'aria-label': 'Leyenda' },
    h('span', {}, h('b', { class: 'key-pk', text: 'PK ' }), 'llave primaria'),
    h('span', {}, h('b', { class: 'key-fk', style: { color: 'var(--accent)' }, text: 'FK ' }), 'llave foránea (la flecha apunta a la tabla referenciada)'),
    h('span', {}, h('i', { style: { borderTopColor: 'var(--k-trust)', borderTopStyle: 'dashed' } }), 'referencia lógica entre bases (sin FK)'),
    h('span', { class: 'muted', text: '? = admite NULL' }));

  state.afterMount = redraw;
  return h('div', { class: 'fill' },
    h('div', { class: 'modebar' }, pick),
    h('div', { class: 'system' }, h('div', { class: 'canvas' }, svg, toolbar, legend), panel));
}

function renderErPanel(panel, placed, key) {
  panel.replaceChildren();
  const b = key ? placed[key] : null;
  if (!b) {
    const tables = M.databases.reduce((n, d) => n + d.tables.length, 0);
    const fks = M.databases.reduce((n, d) => n + d.tables.reduce((m, t) => m + t.fks.length, 0), 0);
    put(panel, 
      h('h2', { text: 'Ingeniería inversa de la BD' }),
      h('p', { class: 'hint', text: 'Reconstruido desde el código: migraciones SQL (ministores, media) y el schema de Drizzle (identity). Clic en una tabla para ver sus columnas, relaciones y qué código la toca.' }),
      h('h3', { text: 'Resumen' }),
      h('dl', { class: 'kv' },
        h('dt', { text: 'Bases' }), h('dd', { text: String(M.databases.length) }),
        h('dt', { text: 'Tablas' }), h('dd', { text: String(tables) }),
        h('dt', { text: 'Llaves foráneas' }), h('dd', { text: String(fks) }),
        h('dt', { text: 'Refs. lógicas' }), h('dd', { text: String(M.logicalRefs.length) })),
      h('h3', { text: 'Cómo leerlo' }),
      h('p', { text: 'De izquierda a derecha: primero las tablas de las que dependen las demás (catálogos), luego las que las referencian.' }),
    );
    return;
  }
  const t = b.table;
  const [dbId] = key.split('.');
  const db = M.databases.find((d) => d.id === dbId);
  const refsTo = t.fks;
  const refsFrom = db.tables.flatMap((x) => x.fks.filter((f) => f.refTable === t.name).map((f) => ({ table: x.name, col: f.column, refCol: f.refColumn })));
  const logical = M.logicalRefs.filter((r) => r.from.startsWith(`${key}.`) || r.to.startsWith(`${key}.`));
  const jump = (name) => h('button', { class: 'linkish mono', type: 'button', text: name, onclick: () => { state.erSel = `${dbId}.${name}`; render(); } });

  put(panel, 
    h('h2', { class: 'mono', text: t.name }),
    h('p', {}, h('span', { class: 'badge', text: `🗄️ ${dbId}` }), ' ', h('span', { class: 'badge', text: db.orm }), t.entity ? [' ', h('span', { class: 'badge', text: t.entity })] : null,
      db.orm === 'TypeORM' && !t.hasEntity ? [' ', h('span', { class: 'badge dev', text: 'sin entidad ORM' })] : null),
  );

  if (t.usedBy?.length) {
    put(panel, h('h3', { text: 'Código que la toca' }),
      h('ul', { class: 'list' }, t.usedBy.map((u) => h('li', {},
        h('button', { class: 'linkish', type: 'button', text: u.class, onclick: () => go('inside', { inside: { service: u.service, selected: `${u.service}:${u.class}` } }) }),
        ' ', h('span', { class: 'ops', title: 'C crea · R lee · U actualiza · D borra', text: u.ops.join('') }), h('div', { class: 'muted mono', text: u.file.split('/').pop() })))));
  }
  if (refsTo.length) {
    put(panel, h('h3', { text: 'Referencia a' }),
      h('ul', { class: 'list' }, refsTo.map((f) => h('li', {}, h('code', { text: f.column }), ' → ', jump(f.refTable), h('span', { class: 'muted mono', text: `.${f.refColumn}` })))));
  }
  if (refsFrom.length) {
    put(panel, h('h3', { text: 'Referenciada por' }),
      h('ul', { class: 'list' }, refsFrom.map((f) => h('li', {}, jump(f.table), h('span', { class: 'muted mono', text: `.${f.col}` })))));
  }
  if (logical.length) {
    put(panel, h('h3', { text: 'Referencias lógicas' }),
      h('ul', { class: 'list' }, logical.map((r) => h('li', {}, h('code', { text: r.from }), ' → ', h('code', { text: r.to }), h('div', { class: 'muted', text: r.note })))));
  }
  const fkSet = new Set(t.fks.map((f) => f.column));
  put(panel, h('h3', { text: `Columnas (${t.columns.length})` }),
    h('ul', { class: 'cols', style: { listStyle: 'none', padding: 0, margin: 0 } }, t.columns.map((c) => h('li', {},
      h('span', { class: c.pk ? 'pk' : fkSet.has(c.name) ? 'fkm' : '', text: c.pk ? 'PK' : fkSet.has(c.name) ? 'FK' : '' }),
      h('span', {}, c.name, c.nullable ? h('span', { class: 'muted', text: ' ?' }) : null, c.unique ? h('span', { class: 'muted', text: ' · único' }) : null),
      h('span', { class: 'type', text: c.type })))));
}

function viewDataSwitch() {
  const bar = h('div', { class: 'modebar' }, h('div', { class: 'seg', role: 'group', 'aria-label': 'Modo de la vista' },
    [['er', 'Diagrama ER'], ['cards', 'Tablas y columnas']].map(([m, t]) =>
      h('button', { type: 'button', 'aria-pressed': String(state.dmode === m), text: t, onclick: () => { state.dmode = m; render(); } }))));
  const body = state.dmode === 'er' ? viewEr() : viewDataCards();
  return h('div', { class: 'fill' }, bar, body);
}
VIEWS.data = viewDataSwitch;
