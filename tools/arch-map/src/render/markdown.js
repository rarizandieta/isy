const safe = (id) => id.replace(/[^\w]/g, '_');

function containers(model) {
  const lines = ['```mermaid', 'flowchart LR'];
  const dbs = model.nodes.filter((n) => n.kind === 'database');
  for (const n of model.nodes.filter((x) => x.kind !== 'database' && !x.devOnly)) {
    lines.push(`  ${safe(n.id)}["${n.label}"]`);
  }
  if (dbs.length) {
    lines.push('  subgraph pg["PostgreSQL"]');
    for (const d of dbs) lines.push(`    ${safe(d.id)}[("${d.label}")]`);
    lines.push('  end');
  }
  for (const e of model.edges) {
    if (e.kind === 'startup' || e.devOnly) continue;
    const to = e.to === 'postgres' ? 'pg' : safe(e.to);
    const label = e.label ? `|"${e.label}"|` : '';
    lines.push(`  ${safe(e.from)} -->${label} ${to}`);
  }
  lines.push('```');
  return lines.join('\n');
}

function securityText(model) {
  const S = model.security;
  const lines = [
    `**${S.signers.map((x) => x.service).join(', ')}** firma el access token (\`${S.secret.algorithm}\`) con \`${S.secret.key}\` y ` +
      `**${[...new Set(S.verifiers.map((x) => x.service))].join(', ')}** lo verifica con el mismo secreto: ` +
      'no hay llamada de red entre ellos. Comparten el secreto y la blocklist de Redis.',
    '',
    '| Dónde se valida | Cómo | ¿Blocklist? | Qué protege |',
    '|---|---|---|---|',
    ...S.validators.map((v) => `| ${v.where} | ${v.how} | ${v.checksBlocklist ? 'sí' : 'no'} | ${v.scope.map((x) => `\`${x}\``).join(' ')} |`),
    '',
    '**Cabeceras que el gateway inyecta:** ' + S.headers.injected.map((h) => `\`${h.name}\``).join(', ') +
      (S.headers.removesAuthorization ? ' (y quita `Authorization` en rutas protegidas).' : '.'),
    '',
    '### Hallazgos',
    '',
    ...S.findings.map((f) => `- ${f.level === 'warn' ? '⚠' : 'ℹ'} **${f.title}.** ${f.detail}${f.fix ? ` _Qué hacer:_ ${f.fix}` : ''}`),
  ];
  return lines.join('\n');
}

function insideGraph(svc, g) {
  const lines = ['```mermaid', 'flowchart LR'];
  for (const n of g.nodes) {
    const label = `${n.name}`.replace(/"/g, "'");
    const id = safe(n.id);
    lines.push(n.kind === 'table' ? `  ${id}[("${label}")]` : n.kind === 'port' ? `  ${id}{{"${label}"}}` : `  ${id}["${label}"]`);
  }
  for (const e of g.edges) {
    const label = e.kind === 'data' ? `|"${(e.ops ?? []).join('')}"|` : e.kind === 'binds' ? '|"implementa"|' : '';
    lines.push(`  ${safe(e.from)} ${e.kind === 'binds' || e.kind === 'lib' ? '-.->' : '-->'}${label} ${safe(e.to)}`);
  }
  lines.push('```');
  return lines.join('\n');
}

function er(db) {
  const lines = ['```mermaid', 'erDiagram'];
  for (const t of db.tables) {
    lines.push(`  ${t.name} {`);
    for (const c of t.columns) {
      const key = c.pk ? ' PK' : t.fks.some((f) => f.column === c.name) ? ' FK' : '';
      lines.push(`    ${c.type.replace(/[^\w]/g, '_')} ${c.name}${key}`);
    }
    lines.push('  }');
  }
  for (const t of db.tables) {
    for (const f of t.fks) lines.push(`  ${f.refTable} ||--o{ ${t.name} : "${f.column}"`);
  }
  lines.push('```');
  return lines.join('\n');
}

function sequence(flow, model) {
  const label = (id) => model.nodes.find((n) => n.id === id)?.label ?? id;
  const lines = ['```mermaid', 'sequenceDiagram'];
  for (const p of flow.participants) lines.push(`  participant ${safe(p)} as ${label(p)}`);
  for (const s of flow.steps) {
    const arrow = s.dashed ? '-->>' : '->>';
    lines.push(`  ${safe(s.from)}${arrow}${safe(s.to)}: ${s.label.replace(/[;#]/g, ',')}`);
  }
  lines.push('```');
  return lines.join('\n');
}

/** Versión en Markdown (Mermaid): se ve en GitHub y en el preview del IDE. */
export function renderMarkdown(model) {
  const out = [
    `# Arquitectura de ${model.project}`,
    '',
    '> Generado automáticamente por `tools/arch-map`. No lo edites a mano: ejecuta `npm run build` en `tools/arch-map`.',
    '> Versión interactiva: [`index.html`](./index.html).',
    '',
    '## Contenedores y conexiones',
    '',
    containers(model),
    '',
    '## Rutas del gateway',
    '',
    '| Servicio | Prefijos | Acceso |',
    '|---|---|---|',
    ...model.routes.map(
      (r) => `| ${r.targetHost} (${r.name}) | ${r.prefixes.map((p) => `\`${p}\``).join(' ')} | ${r.protected ? 'JWT' : 'público'} |`,
    ),
    '',
    '## Endpoints',
    '',
    '| Servicio | Método | Ruta pública | Acceso | Descripción |',
    '|---|---|---|---|---|',
    ...model.endpoints.map((e) => {
      const access = !e.reachable ? 'interno' : e.protected ? 'JWT (gateway)' : e.serviceGuard ? `servicio: ${e.serviceGuard}` : 'público';
      return `| ${e.service} | ${e.method} | \`${e.publicPath ?? e.path}\` | ${access} | ${e.doc.replace(/\|/g, '/')} |`;
    }),
    '',
    '## Seguridad y tokens',
    '',
    securityText(model),
    '',
    '## Estructura interna de los servicios',
    '',
    ...Object.entries(model.components).flatMap(([svc, g]) => [`### ${svc}`, '', insideGraph(svc, g), '']),
    '## Bases de datos',
  ];

  for (const db of model.databases) {
    out.push('', `### ${db.id} (${db.service} · ${db.orm})`, '', er(db));
  }
  if (model.logicalRefs.length) {
    out.push('', '### Referencias lógicas entre bases', '');
    for (const r of model.logicalRefs) out.push(`- \`${r.from}\` → \`${r.to}\`: ${r.note}`);
  }

  if (model.redis.length) {
    out.push('', '## Redis', '', '| Servicio | Clave | Acceso | Para qué |', '|---|---|---|---|');
    for (const r of model.redis) out.push(`| ${r.service} | \`${r.prefix}\` | ${r.access} | ${r.purpose} |`);
  }

  out.push('', '## Flujos');
  for (const f of model.flows) out.push('', `### ${f.title}`, '', f.summary, '', sequence(f, model));

  if (model.warnings.length) {
    out.push('', '## Avisos', '', ...model.warnings.map((w) => `- ${w}`));
  }
  out.push('');
  return out.join('\n');
}
