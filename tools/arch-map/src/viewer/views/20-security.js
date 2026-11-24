/* ---------- Vista: Seguridad y tokens ---------- */

function secDiagram(S) {
  const W = 1000, Hh = 540;
  const svg = s('svg', { class: 'secsvg', viewBox: `0 0 ${W} ${Hh}`, role: 'img',
    'aria-label': 'Diagrama de cómo se emite y valida el token entre identity y el gateway' });
  const colors = { purple: 'var(--k-gateway)', blue: 'var(--k-client)', red: 'var(--k-redis)', gold: 'var(--k-trust)', gray: 'var(--muted)' };

  const defs = s('defs', {});
  for (const [name, c] of Object.entries(colors)) {
    defs.append(s('marker', { id: `sm-${name}`, viewBox: '0 0 10 10', refX: 9, refY: 5, markerWidth: 7, markerHeight: 7, orient: 'auto-start-reverse' },
      s('path', { d: 'M0 0 L10 5 L0 10 z', style: { fill: c } })));
  }
  svg.append(defs);

  const gwVal = S.validators.find((v) => v.kind === 'gateway');
  const idGuard = S.validators.find((v) => v.kind === 'guard');
  const alg = S.secret.algorithm;

  const box = (x, y, w, hh, color, title, lines) => {
    const g = s('g', {}, s('rect', { class: 'box', x, y, width: w, height: hh, rx: 14, style: { stroke: color } }),
      s('text', { class: 'bt', x: x + 14, y: y + 26, style: { fill: color }, text: title }));
    lines.forEach((l, i) => g.append(s('text', { class: l.warn ? 'small warnmark' : 'small', x: x + 14, y: y + 48 + i * 17, text: l.text })));
    svg.append(g);
  };
  const path = (d, color, { dashed = false, end = true, start = false } = {}) =>
    svg.append(s('path', { class: 'a', d, style: { stroke: colors[color] }, 'stroke-dasharray': dashed ? '6 5' : null,
      'marker-end': end ? `url(#sm-${color})` : null, 'marker-start': start ? `url(#sm-${color})` : null }));
  const text = (x, y, str, cls = 'lbl', anchor = 'middle', color) =>
    svg.append(s('text', { class: cls, x, y, 'text-anchor': anchor, style: color ? { fill: color } : null, text: str }));

  // Cajas
  box(400, 24, 250, 130, 'var(--k-service)', 'identity · emite el token', [
    { text: `Firma el JWT ${alg} con ${S.secret.key}` },
    { text: 'Claims: sub, email, roles, profileId, profileType' },
    { text: `jti único · access ${S.ttl.access ?? '?'}s · refresh ${S.ttl.refresh ?? '?'}s` },
    idGuard ? { text: `${idGuard.guard}: solo firma, sin blocklist ⚠`, warn: !idGuard.checksBlocklist } : { text: '' },
  ]);
  box(400, 225, 250, 150, 'var(--k-gateway)', 'API Gateway · valida el token', [
    { text: `① verifica la firma ${gwVal ? alg : '?'} con ${S.secret.key}` },
    { text: gwVal?.checksBlocklist ? '② EXISTS bl:<jti> (¿fue revocado?)' : '② (no consulta la blocklist)' },
    { text: `③ inyecta ${S.headers.injected.filter((x) => x.onlyProtected).map((x) => x.name.replace('x-', '')).join(', ') || '—'}` },
    { text: S.headers.removesAuthorization ? '④ quita Authorization antes de reenviar' : '' },
    { text: 'Solo en rutas protegidas (no /auth, /feed…)' },
  ]);
  box(30, 245, 190, 90, 'var(--k-client)', 'App móvil', [{ text: 'Guarda access + refresh' }, { text: 'Envía el Bearer en cada petición' }]);
  box(400, 430, 250, 80, 'var(--k-redis)', 'Redis · blocklist', [{ text: `${S.blocklist.prefix}<jti> con TTL = vida restante` }, { text: S.blocklist.failOpen ? 'Si Redis cae: fail-open' : '' }]);
  const consumer = [...new Set(S.headers.consumers.map((c) => c.service))];
  box(790, 245, 190, 100, 'var(--k-service)', consumer.join(', ') || 'microservicios', [{ text: 'NO lee el JWT' }, { text: 'Confía en las cabeceras x-*' }, { text: 'que pone el gateway' }]);

  // Flechas
  path('M400 90 C 280 90, 130 140, 125 245', 'blue');
  text(205, 112, '① login / refresh:', 'lbl', 'middle');
  text(205, 127, 'devuelve el JWT', 'small', 'middle');
  path('M220 290 L400 290', 'purple');
  text(310, 276, '② Authorization: Bearer <JWT>', 'lbl');
  path('M525 375 L525 430', 'red');
  text(535, 408, `③ EXISTS ${S.blocklist.prefix}<jti>`, 'lbl', 'start');
  path('M650 70 C 705 70, 705 470, 650 470', 'red', { dashed: true });
  text(706, 455, 'logout: SET bl:<jti> EX ttl', 'small', 'start');
  path('M650 300 L790 300', 'purple');
  text(722, 266, '④ x-user-id', 'small', 'start');
  text(722, 280, 'x-profile-id', 'small', 'start');
  text(722, 322, 'x-profile-type', 'small', 'start');
  // Confianza por secreto compartido (sin llamada de red).
  path('M470 154 L470 225', 'gold', { dashed: true, end: false });
  text(460, 182, `${S.secret.key} compartido`, 'lbl', 'end', 'var(--k-trust)');
  text(460, 198, '(no se llaman entre sí)', 'small', 'end');
  // Proxy de rutas /auth
  path('M590 225 L590 154', 'purple');
  text(600, 182, 'proxy /auth', 'lbl', 'start');
  text(600, 198, '(ruta pública)', 'small', 'start');
  return svg;
}

function viewSecurity() {
  const S = M.security;
  if (!S) return h('div', { class: 'page' }, h('p', { class: 'muted', text: 'No hay datos de seguridad.' }));
  const signers = S.signers.map((x) => x.service).join(', ');
  const verifiers = [...new Set(S.verifiers.map((x) => x.service))].join(', ');
  const accessMin = S.ttl.access ? Math.round(Number(S.ttl.access) / 60) : '?';
  const refreshDays = S.ttl.refresh ? Math.round(Number(S.ttl.refresh) / 86400) : '?';

  const findings = [...S.findings].sort((a, b) => (a.level === b.level ? 0 : a.level === 'warn' ? -1 : 1));

  const claimRows = S.claims.emitted.map((c) => {
    const headers = Object.entries(S.claims.headerFromClaim).filter(([, claim]) => claim === c.name).map(([hd]) => hd);
    return h('tr', {},
      h('td', {}, h('code', { text: c.name }), c.optional ? h('span', { class: 'muted', text: ' ?' }) : null),
      h('td', {}, h('code', { class: 'muted', text: c.type })),
      h('td', { text: c.doc || '—' }),
      h('td', {}, S.claims.readByGateway.includes(c.name) ? h('span', { class: 'yes', text: '✓' }) : h('span', { class: 'muted', text: '—' })),
      h('td', {}, headers.length ? headers.map((x) => h('code', { class: 'chip', text: x })) : h('span', { class: 'muted', text: '—' })));
  });

  const headerRows = [
    ...S.headers.injected.map((x) => h('tr', {},
      h('td', {}, h('code', { text: x.name })),
      h('td', { text: x.source }),
      h('td', {}, x.onlyProtected ? 'Solo rutas protegidas' : 'Todas las rutas'),
      h('td', {}, S.headers.stripped.includes(x.name) ? h('span', { class: 'yes', text: '✓ se descarta si lo manda el cliente' }) : h('span', { class: 'muted', text: '—' })),
      h('td', {}, S.headers.consumers.filter((c) => c.header === x.name).map((c) => h('div', {}, h('code', { text: c.service }), ' ', h('span', { class: 'muted', text: c.file.split('/').pop() })))))),
    h('tr', {}, h('td', {}, h('code', { text: 'authorization' })), h('td', { text: 'Lo manda el cliente (Bearer <JWT>)' }),
      h('td', { text: 'Se elimina en rutas protegidas' }), h('td', {}, h('span', { class: S.headers.removesAuthorization ? 'yes' : 'no', text: S.headers.removesAuthorization ? '✓ el microservicio no recibe el JWT' : '✗ se reenvía' })),
      h('td', { text: 'En rutas públicas (/auth) llega intacto a identity, que valida con su propio guard.' })),
  ];

  return h('div', { class: 'page' }, h('div', { class: 'page-inner' },
    h('section', { class: 'card' },
      h('h2', { text: '¿Cómo se valida un token entre identity y el gateway?' }),
      h('p', {}, h('strong', { text: signers }), ' firma el access token (', h('code', { text: S.secret.algorithm }), ') con ', h('code', { text: S.secret.key }),
        '. ', h('strong', { text: verifiers }), ' lo verifica con el ', h('strong', { text: 'mismo secreto' }), ': ',
        h('strong', { text: 'no hay ninguna llamada de red entre ellos' }), ' para validar un token. Lo único que comparten es el secreto y la blocklist de Redis.'),
      h('p', { class: 'muted', text: `El access token dura ${accessMin} min; el refresh token es opaco (identity guarda solo su hash) y dura ${refreshDays} días.` }),
      h('div', { class: 'seq' }, secDiagram(S))),

    h('section', {},
      h('h2', { style: { margin: '0 0 10px' }, text: `Hallazgos automáticos (${findings.length})` }),
      h('div', { class: 'sec-grid' }, findings.map((f) => h('article', { class: `card finding ${f.level}` },
        h('h3', { text: `${f.level === 'warn' ? '⚠' : 'ℹ'} ${f.title}` }),
        h('p', { text: f.detail }),
        f.fix ? h('div', { class: 'fix' }, h('strong', { text: 'Qué hacer: ' }), f.fix) : null)))),

    h('section', { class: 'card' },
      h('h2', { text: 'Dónde se valida un token' }),
      h('table', {},
        h('thead', {}, h('tr', {}, ['Dónde', 'Cómo', '¿Consulta la blocklist?', 'Qué protege'].map((t) => h('th', { text: t })))),
        h('tbody', {}, S.validators.map((v) => h('tr', {},
          h('td', {}, h('strong', { text: v.where }), v.file ? h('div', { class: 'muted mono', text: v.file.split('/').pop() }) : null),
          h('td', { text: v.how }),
          h('td', {}, h('span', { class: v.checksBlocklist ? 'yes' : 'no', text: v.checksBlocklist ? '✓ sí' : '✗ no' })),
          h('td', {}, v.scope.map((x) => h('div', {}, h('code', { text: x }))))))))),

    h('section', { class: 'card' },
      h('h2', { text: 'Claims del JWT' }),
      h('table', {},
        h('thead', {}, h('tr', {}, ['Claim', 'Tipo', 'Qué es', 'Lo lee el gateway', 'Se convierte en cabecera'].map((t) => h('th', { text: t })))),
        h('tbody', {}, claimRows))),

    h('section', { class: 'card' },
      h('h2', { text: 'Contrato de cabeceras (gateway → microservicios)' }),
      h('p', { class: 'muted', text: 'Los microservicios no leen el JWT: confían en estas cabeceras. Por eso el gateway las descarta si vienen del cliente (anti-spoofing).' }),
      h('table', {},
        h('thead', {}, h('tr', {}, ['Cabecera', 'Origen', 'Cuándo', 'Anti-spoofing', 'Quién la consume'].map((t) => h('th', { text: t })))),
        h('tbody', {}, headerRows))),

    h('section', { class: 'card' },
      h('h2', { text: 'Blocklist de tokens revocados (Redis)' }),
      h('dl', { class: 'kv' },
        h('dt', { text: 'Clave' }), h('dd', {}, h('code', { text: `${S.blocklist.prefix}<jti>` }), ' con TTL = vida restante del access token'),
        h('dt', { text: 'La escribe' }), h('dd', {}, S.blocklist.writers.map((w) => h('div', {}, h('strong', { text: w.service }), ' ', h('code', { class: 'muted', text: w.file.split('/').pop() })))),
        h('dt', { text: 'La lee' }), h('dd', {}, S.blocklist.readers.map((w) => h('div', {}, h('strong', { text: w.service }), ' ', h('code', { class: 'muted', text: w.file.split('/').pop() })))),
        h('dt', { text: 'Si Redis cae' }), h('dd', { text: S.blocklist.failOpen ? 'fail-open: deja pasar (prioriza disponibilidad)' : 'rechaza' })))));
}

VIEWS.security = viewSecurity;
