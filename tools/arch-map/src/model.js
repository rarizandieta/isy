import path from 'node:path';
import { ROOT, exists, read } from './util.js';
import { collectCompose } from './collectors/compose.js';
import { collectNginx } from './collectors/nginx.js';
import { collectGatewayPipeline, collectGatewayRoutes } from './collectors/gateway.js';
import { collectEndpoints, collectStaticAssets, pathMatchesPrefix } from './collectors/controllers.js';
import { collectDatabases } from './collectors/databases.js';
import { collectRedis } from './collectors/redis.js';
import { collectComponents } from './collectors/components.js';
import { collectSecurity } from './collectors/security.js';

const LABELS = {
  nginx: 'nginx',
  gateway: 'API Gateway',
  postgres: 'PostgreSQL',
  redis: 'Redis',
  adminer: 'Adminer',
};

const LAYER = { client: 0, edge: 1, gateway: 2, service: 3, postgres: 4, redis: 4, tool: 4, other: 3 };

const KIND_DESC = {
  client: 'Cliente de la plataforma. Habla únicamente con el borde (nginx).',
  edge: 'Borde de la plataforma: termina TLS y reenvía al gateway.',
  gateway: 'Enruta hacia los microservicios, valida el JWT y propaga la identidad por cabeceras.',
  service: 'Microservicio NestJS independiente con su propia base de datos.',
  postgres: 'Una sola instancia de PostgreSQL con una base de datos por microservicio.',
  redis: 'Estado efímero (sin volumen): rate limit y blocklist de tokens revocados.',
  tool: 'Herramienta de desarrollo. No existe en producción.',
};

const edgeId = (from, to, kind) => `${from}->${to}:${kind}`;

function addEdge(edges, edge) {
  const id = edgeId(edge.from, edge.to, edge.kind);
  const existing = edges.find((e) => e.id === id);
  if (existing) {
    existing.details.push(...edge.details);
    return;
  }
  edges.push({ id, ...edge });
}

/** Construye el modelo completo de la arquitectura leyendo el repositorio. */
export function buildModel() {
  const warnings = [];
  const sources = new Set();
  const addSources = (list = []) => list.forEach((s) => sources.add(s));

  const compose = collectCompose();
  addSources(compose.sources);
  const nginx = collectNginx();
  addSources(nginx.sources);
  const gw = collectGatewayRoutes();
  addSources(gw.sources);
  const pipelineInfo = collectGatewayPipeline();
  addSources(pipelineInfo.sources);

  const curated = JSON.parse(read(path.join(import.meta.dirname, '..', 'curated.json')));
  const byName = Object.fromEntries(compose.services.map((s) => [s.name, s]));

  // --- Endpoints (controllers) y su exposición real a través del gateway ----
  const codeServices = compose.services.filter((s) => s.buildContext && /^backend\//.test(s.buildContext));
  const edgeLocation = nginx.servers.flatMap((s) => s.locations).find((l) => l.upstream === 'gateway');
  const edgePrefix = edgeLocation ? edgeLocation.path.replace(/\/$/, '') : '';

  const endpoints = [];
  for (const svc of codeServices) {
    const found = [
      ...collectEndpoints(svc.name, svc.buildContext),
      ...collectStaticAssets(svc.name, svc.buildContext),
    ];
    for (const ep of found) {
      sources.add(ep.file);
      let exposure;
      if (svc.name === 'gateway') {
        exposure = { reachable: true, route: '(propio del gateway)', protected: false };
      } else {
        const route = gw.routes.find((r) => pathMatchesPrefix(ep.path, r.prefixes));
        exposure =
          route && route.targetHost === svc.name
            ? { reachable: true, route: route.name, protected: route.protected }
            : { reachable: false, route: null, protected: false };
      }
      endpoints.push({
        ...ep,
        ...exposure,
        publicPath: exposure.reachable ? `${edgePrefix}${ep.path}` : null,
      });
    }
  }

  // --- Bases de datos ------------------------------------------------------
  const dbInfo = collectDatabases(compose.services);
  warnings.push(...dbInfo.warnings);
  addSources(dbInfo.sources);

  // --- Redis ---------------------------------------------------------------
  const redisUsage = collectRedis(codeServices.map((s) => ({ name: s.name, dir: s.buildContext })));
  redisUsage.forEach((u) => sources.add(u.file));

  // --- Por dentro de cada servicio (clases, DI, operaciones sobre tablas) ----
  const compInfo = collectComponents({
    services: codeServices,
    databases: dbInfo.databases,
    endpoints,
    redisUsage,
    gatewayPipeline: pipelineInfo.pipeline,
    gatewayRoutes: gw.routes,
  });
  const components = compInfo.components;
  addSources(compInfo.sources);

  // Quién toca cada tabla y con qué operaciones (ingeniería inversa del código).
  for (const [service, graph] of Object.entries(components)) {
    const nodeMap = Object.fromEntries(graph.nodes.map((n) => [n.id, n]));
    for (const edge of graph.edges.filter((e) => e.kind === 'data')) {
      const target = nodeMap[edge.to];
      const from = nodeMap[edge.from];
      const db = dbInfo.databases.find((d) => d.id === target?.db);
      const table = db?.tables.find((t) => t.name === target.name);
      if (!table || !from) continue;
      table.entity = target.entity ?? table.entity ?? null;
      (table.usedBy ??= []).push({ service, class: from.name, kind: from.kind, ops: edge.ops ?? [], file: from.file });
    }
  }

  // --- Seguridad: contrato del token entre identity y el gateway ------------
  const secInfo = collectSecurity({
    compose: compose.services,
    services: codeServices,
    endpoints,
    routes: gw.routes,
    redisUsage,
    components,
    gatewayFiles: {
      main: path.join(ROOT, 'backend', 'gateway', 'src', 'main.ts'),
      proxies: path.join(ROOT, 'backend', 'gateway', 'src', 'proxy', 'create-service-proxies.ts'),
    },
  });
  const security = secInfo.security;
  addSources(secInfo.sources);

  // --- Nodos ---------------------------------------------------------------
  const nodes = [];
  if (exists(path.join(ROOT, 'mobile'))) {
    nodes.push({
      id: 'app',
      label: 'App móvil',
      kind: 'client',
      layer: LAYER.client,
      subtitle: 'Flutter · mobile/',
      description: KIND_DESC.client,
    });
  }

  for (const svc of compose.services) {
    const eps = endpoints.filter((e) => e.service === svc.name);
    const publicPorts = svc.ports.filter((p) => !p.devOnly);
    const internalPort = svc.env.find((e) => e.key === 'PORT')?.rawValue;
    nodes.push({
      id: svc.name,
      label: LABELS[svc.name] ?? svc.name,
      kind: svc.kind,
      layer: LAYER[svc.kind] ?? 3,
      subtitle: svc.buildContext ?? svc.image ?? '',
      description: KIND_DESC[svc.kind] ?? '',
      devOnly: svc.devOnly,
      internalPort: internalPort ?? null,
      ports: svc.ports,
      exposedToHost: publicPorts.length > 0,
      env: svc.env.map(({ key, value, masked }) => ({ key, value, masked })),
      dependsOn: svc.dependsOn,
      volumes: svc.volumes,
      healthcheck: svc.healthcheck,
      endpointCount: eps.length,
    });
  }

  for (const db of dbInfo.databases) {
    nodes.push({
      id: `db:${db.id}`,
      label: db.id,
      kind: 'database',
      layer: LAYER.postgres,
      parent: db.host,
      subtitle: `${db.orm} · ${db.tables.length} tablas`,
      description: `Base de datos del servicio ${db.service}.`,
      owner: db.service,
    });
  }

  // --- Aristas -------------------------------------------------------------
  const edges = [];
  const nginxNode = byName.nginx;
  if (nginxNode && nodes.some((n) => n.id === 'app')) {
    const tls = nginx.servers.find((s) => s.tls);
    addEdge(edges, {
      from: 'app',
      to: 'nginx',
      kind: 'https',
      label: tls ? `HTTPS :${tls.port}` : 'HTTP',
      details: ['Único punto de entrada en producción.'],
    });
  }
  const gwNode = byName.gateway;
  if (gwNode && nodes.some((n) => n.id === 'app')) {
    const devPort = gwNode.ports.find((p) => p.devOnly);
    if (devPort) {
      addEdge(edges, {
        from: 'app',
        to: 'gateway',
        kind: 'https',
        label: `dev · HTTP :${devPort.host}`,
        devOnly: true,
        details: ['Solo desarrollo: la app entra directo al gateway, sin nginx ni TLS.'],
      });
    }
  }

  for (const server of nginx.servers) {
    for (const loc of server.locations) {
      if (!byName[loc.upstream]) {
        warnings.push(`nginx reenvía ${loc.path} a "${loc.upstream}", que no es un servicio de compose.`);
        continue;
      }
      addEdge(edges, {
        from: 'nginx',
        to: loc.upstream,
        kind: 'proxy',
        label: `${loc.path} → ${loc.rewrite || '/'}`,
        details: [`location ${loc.path} → http://${loc.upstream}:${loc.port ?? ''}${loc.rewrite}`],
      });
    }
  }

  for (const route of gw.routes) {
    if (!byName[route.targetHost]) {
      warnings.push(`El gateway enruta "${route.name}" a "${route.targetHost}", que no es un servicio de compose.`);
      continue;
    }
    addEdge(edges, {
      from: 'gateway',
      to: route.targetHost,
      kind: 'proxy',
      label: '',
      details: [
        `${route.prefixes.join(', ')} · ${route.protected ? 'protegida (JWT)' : 'pública'}${route.note ? ` — ${route.note}` : ''}`,
      ],
      routes: [{ name: route.name, prefixes: route.prefixes, protected: route.protected }],
    });
  }
  for (const e of edges.filter((x) => x.from === 'gateway' && x.kind === 'proxy')) {
    const prefixes = [...new Set(gw.routes.filter((r) => r.targetHost === e.to).flatMap((r) => r.prefixes))];
    const allProtected = gw.routes.filter((r) => r.targetHost === e.to).every((r) => r.protected);
    const noneProtected = gw.routes.filter((r) => r.targetHost === e.to).every((r) => !r.protected);
    e.label = prefixes.slice(0, 2).join(' ') + (prefixes.length > 2 ? ` +${prefixes.length - 2}` : '');
    e.auth = allProtected ? 'protected' : noneProtected ? 'public' : 'mixed';
  }

  for (const db of dbInfo.databases) {
    addEdge(edges, {
      from: db.service,
      to: `db:${db.id}`,
      kind: 'sql',
      label: db.orm,
      details: [`${db.envKey} → ${db.host}/${db.id}`],
    });
  }

  const redisByService = {};
  for (const u of redisUsage) (redisByService[u.service] ??= []).push(u);
  for (const [service, list] of Object.entries(redisByService)) {
    if (!byName.redis) break;
    addEdge(edges, {
      from: service,
      to: 'redis',
      kind: 'redis',
      label: list.map((u) => `${u.prefix} ${u.access === 'escribe' ? 'W' : u.access === 'lee' ? 'R' : 'RW'}`).join(' '),
      details: list.map((u) => `${u.prefix} ${u.access} (${u.ops.join(', ')}) — ${u.purpose}`),
    });
  }

  // Llamadas HTTP entre servicios declaradas por variables de entorno (excepto el gateway, ya cubierto).
  for (const svc of compose.services) {
    if (svc.name === 'gateway') continue;
    for (const env of svc.env) {
      const m = env.rawValue.match(/^https?:\/\/([\w-]+):\d+/);
      if (m && byName[m[1]] && m[1] !== svc.name) {
        addEdge(edges, {
          from: svc.name,
          to: m[1],
          kind: 'http',
          label: env.key,
          details: [`${env.key} = ${env.value}`],
        });
      }
    }
  }

  // Confianza por secreto compartido: identity firma, otros servicios verifican sin llamarlo.
  if (security.secret.shared) {
    for (const signer of security.signers) {
      for (const verifier of new Set(security.verifiers.map((v) => v.service))) {
        if (verifier === signer.service) continue;
        addEdge(edges, {
          from: signer.service,
          to: verifier,
          kind: 'trust',
          label: security.secret.key,
          details: [
            `${signer.service} firma el access token (${security.secret.algorithm}) con ${security.secret.key}.`,
            `${verifier} lo verifica con el mismo secreto: NO hay llamada de red entre ellos para validar un token.`,
            'La única otra pieza compartida es la blocklist de Redis (bl:<jti>), que identity escribe y el gateway lee.',
          ],
        });
      }
    }
  }

  for (const svc of compose.services) {
    for (const dep of svc.dependsOn) {
      if (!byName[dep]) continue;
      // Un servicio que depende de postgres lo hace de la instancia, no de una base.
      addEdge(edges, {
        from: svc.name,
        to: dep,
        kind: 'startup',
        label: 'depends_on',
        devOnly: svc.devOnly,
        details: [`${svc.name} arranca después de ${dep}.`],
      });
    }
  }

  // --- Validaciones cruzadas ---------------------------------------------
  for (const ep of endpoints) {
    if (ep.usesProfile && ep.reachable && !ep.protected) {
      warnings.push(
        `${ep.method} ${ep.path} (${ep.service}) lee x-profile-id pero su ruta del gateway es pública: el gateway nunca inyectaría esa cabecera.`,
      );
    }
    if (!ep.reachable && ep.path !== '/health') {
      warnings.push(`${ep.method} ${ep.path} (${ep.service}) no está cubierto por ninguna ruta del gateway.`);
    }
  }
  for (const route of gw.routes) {
    for (const prefix of route.prefixes) {
      const covered = endpoints.some((e) => e.service === route.targetHost && pathMatchesPrefix(e.path, [prefix]));
      if (!covered) warnings.push(`El prefijo ${prefix} del gateway (${route.name}) no tiene endpoints en ${route.targetHost}.`);
    }
  }

  // Referencias lógicas entre bases (curadas) validadas contra el esquema.
  const columnExists = (ref) => {
    const [dbId, table, column] = ref.split('.');
    const db = dbInfo.databases.find((d) => d.id === dbId);
    return Boolean(db?.tables.find((t) => t.name === table)?.columns.some((c) => c.name === column));
  };
  const logicalRefs = [];
  for (const ref of curated.logicalRefs ?? []) {
    if (!columnExists(ref.from) || !columnExists(ref.to)) {
      warnings.push(`curated.json: la referencia lógica ${ref.from} → ${ref.to} apunta a una columna que ya no existe.`);
      continue;
    }
    logicalRefs.push(ref);
  }

  // Flujos curados validados contra nodos y endpoints reales.
  const nodeIds = new Set(nodes.map((n) => n.id));
  const endpointKeys = new Set(endpoints.map((e) => `${e.method} ${e.path}`));
  const flows = [];
  for (const flow of curated.flows ?? []) {
    let valid = true;
    for (const p of flow.participants) {
      if (!nodeIds.has(p)) {
        warnings.push(`curated.json: el flujo "${flow.id}" usa el participante "${p}", que ya no existe.`);
        valid = false;
      }
    }
    for (const step of flow.steps) {
      if (step.ref && !endpointKeys.has(step.ref)) {
        warnings.push(`curated.json: el flujo "${flow.id}" referencia ${step.ref}, que ya no existe en el código.`);
      }
    }
    if (valid) flows.push(flow);
  }

  return {
    project: 'Isy',
    generatedAt: new Date().toISOString(),
    sources: [...sources].sort(),
    nodes,
    edges,
    routes: gw.routes,
    pipeline: pipelineInfo.pipeline,
    nginx: nginx.servers,
    endpoints,
    databases: dbInfo.databases,
    logicalRefs,
    redis: redisUsage,
    components,
    security,
    flows,
    volumes: compose.volumes,
    warnings: [...new Set(warnings)],
  };
}
