import path from 'node:path';
import { ROOT, exists, firstSentence, read, rel, walk } from '../util.js';

/**
 * Contrato de seguridad entre servicios: quién firma el JWT, quién lo valida y con
 * qué, qué claims viajan, qué cabeceras inyecta el gateway y quién las consume.
 * Todo se infiere del código; los "hallazgos" son comprobaciones automáticas.
 */

const srcFiles = (dir) => walk(path.join(ROOT, dir, 'src'), (f) => f.endsWith('.ts') && !f.endsWith('.spec.ts'));

/** Campos de una interfaz TypeScript con su comentario. */
function interfaceFields(text, name) {
  const idx = text.search(new RegExp(`interface\\s+${name}\\b`));
  if (idx < 0) return [];
  const open = text.indexOf('{', idx);
  let depth = 0;
  let end = open;
  for (let i = open; i < text.length; i++) {
    if (text[i] === '{') depth++;
    if (text[i] === '}' && --depth === 0) {
      end = i;
      break;
    }
  }
  const body = text.slice(open + 1, end);
  const fields = [];
  let doc = '';
  for (const line of body.split('\n')) {
    const c = line.match(/^\s*\/\*\*\s*(.*?)\s*\*\/\s*$/) ?? line.match(/^\s*\/\/\s*(.*)$/);
    if (c) {
      doc = c[1];
      continue;
    }
    const f = line.match(/^\s*(\w+)(\?)?:\s*([^;]+);/);
    if (f) {
      fields.push({ name: f[1], type: f[3].trim(), optional: Boolean(f[2]), doc });
      doc = '';
    }
  }
  return fields;
}

export function collectSecurity({ compose, services, endpoints, routes, redisUsage, components, gatewayFiles }) {
  const findings = [];
  const sources = new Set();

  /* --- Secreto compartido ------------------------------------------------- */
  const secretKey = 'JWT_SECRET';
  const holders = compose.filter((s) => s.env.some((e) => e.key === secretKey));
  const rawValues = holders.map((s) => s.env.find((e) => e.key === secretKey).rawValue);
  const shared = holders.length > 1 && new Set(rawValues).size === 1;
  const devLiteral = rawValues.some((v) => /dev|change-me|secret/i.test(v));

  /* --- Quién firma y quién verifica -------------------------------------- */
  const signers = [];
  const verifiers = [];
  const algs = {};
  for (const svc of services) {
    for (const f of srcFiles(svc.buildContext)) {
      const text = read(f);
      if (/JwtModule\.register|signAsync\(|jwt\.sign\(/.test(text) && !signers.some((s) => s.service === svc.name)) {
        signers.push({ service: svc.name, file: rel(f) });
      }
      if (/jwt\.verify\(|verifyAsync\(/.test(text) && !verifiers.some((v) => v.service === svc.name && v.file === rel(f))) {
        verifiers.push({ service: svc.name, file: rel(f) });
      }
      const alg = text.match(/algorithms?:\s*\[?\s*'(\w+)'/)?.[1] ?? text.match(/algorithm:\s*'(\w+)'/)?.[1];
      if (alg && /JwtModule|jwt\.verify|verifyAsync|signAsync/.test(text)) algs[svc.name] = alg;
    }
  }
  [...signers, ...verifiers].forEach((x) => sources.add(x.file));
  const algorithm = [...new Set(Object.values(algs))].join(', ') || 'desconocido';

  /* --- Claims ------------------------------------------------------------- */
  let emitted = [];
  let readByGateway = [];
  for (const svc of services) {
    for (const f of srcFiles(svc.buildContext)) {
      const text = read(f);
      if (/interface\s+AccessTokenClaims\b/.test(text)) {
        emitted = [...interfaceFields(text, 'AccessTokenClaims'), ...interfaceFields(text, 'AccessTokenPayload')];
        sources.add(rel(f));
      }
      if (svc.name === 'gateway' && /interface\s+AccessClaims\b/.test(text)) {
        readByGateway = interfaceFields(text, 'AccessClaims');
        sources.add(rel(f));
      }
    }
  }

  /* --- Cabeceras que el gateway inyecta ---------------------------------- */
  const proxyFile = gatewayFiles?.proxies;
  const proxyText = proxyFile && exists(proxyFile) ? read(proxyFile) : '';
  if (proxyFile) sources.add(rel(proxyFile));
  const stripped = [...(proxyText.match(/IDENTITY_HEADERS\s*=\s*\[([^\]]*)\]/)?.[1] ?? '').matchAll(/'([^']+)'/g)].map((m) => m[1]);
  const fromClaim = {};
  for (const m of proxyText.matchAll(/setHeader\('(x-[\w-]+)',\s*String\(\s*gReq\.auth\??\.(\w+)\s*\)\)/g)) fromClaim[m[1]] = m[2];
  const injected = [
    ...(/setHeader\('x-correlation-id'/.test(proxyText)
      ? [{ name: 'x-correlation-id', source: 'generado en el gateway (o el del cliente si es válido)', onlyProtected: false }]
      : []),
    ...Object.entries(fromClaim).map(([name, claim]) => ({ name, source: `claim "${claim}" del JWT`, onlyProtected: true })),
  ];
  const removesAuthorization = /removeHeader\('authorization'\)/.test(proxyText);

  const consumers = [];
  for (const svc of services) {
    if (svc.name === 'gateway') continue;
    for (const f of srcFiles(svc.buildContext)) {
      const text = read(f);
      // Dos formas de leer una cabecera: @Headers('x-…') o req.headers['x-…'] (p. ej. en un guard).
      for (const m of text.matchAll(/@Headers\(\s*'(x-[\w-]+)'|headers\[\s*'(x-[\w-]+)'\s*\]/g)) {
        m[1] ??= m[2];
        if (!consumers.some((c) => c.header === m[1] && c.service === svc.name && c.file === rel(f))) {
          consumers.push({ header: m[1], service: svc.name, file: rel(f) });
        }
      }
    }
  }

  /* --- Blocklist ---------------------------------------------------------- */
  const bl = redisUsage.filter((u) => u.prefix === 'bl:');
  const blWriters = bl.filter((u) => /escribe/.test(u.access)).map((u) => ({ service: u.service, file: u.file }));
  const blReaders = bl.filter((u) => /lee/.test(u.access)).map((u) => ({ service: u.service, file: u.file }));
  const failOpen = bl.some((u) => /fail-open/i.test(read(path.join(ROOT, u.file))));

  /* --- Puntos de validación ---------------------------------------------- */
  const gatewayMain = gatewayFiles?.main && exists(gatewayFiles.main) ? read(gatewayFiles.main) : '';
  const gatewayChecksBlocklist = /isTokenBlocked\(/.test(gatewayMain);
  const validators = [
    {
      where: 'gateway',
      how: `Firma ${algs.gateway ?? 'HS256'} con ${secretKey}${gatewayChecksBlocklist ? ' + consulta la blocklist en Redis' : ''}`,
      checksBlocklist: gatewayChecksBlocklist,
      scope: routes.filter((r) => r.protected).flatMap((r) => r.prefixes),
      kind: 'gateway',
    },
  ];

  const guardNodes = Object.entries(components)
    .flatMap(([service, c]) => c.nodes.filter((n) => n.kind === 'guard').map((n) => ({ service, node: n })));
  for (const { service, node } of guardNodes) {
    const text = read(path.join(ROOT, node.file));
    const checks = /blocklist/i.test(text);
    const eps = endpoints.filter((e) => e.service === service && e.serviceGuard === node.name);
    validators.push({
      where: service,
      how: `${node.name}: ${checks ? 'firma + blocklist' : `solo firma (${algs[service] ?? 'HS256'}), sin consultar la blocklist`}`,
      checksBlocklist: checks,
      scope: eps.map((e) => `${e.method} ${e.publicPath ?? e.path}`),
      kind: 'guard',
      guard: node.name,
      file: node.file,
      exposedPublicly: eps.some((e) => e.reachable && !e.protected),
    });
    sources.add(node.file);
  }

  /* --- Hallazgos automáticos --------------------------------------------- */
  const weak = validators.filter((v) => v.kind === 'guard' && !v.checksBlocklist && v.exposedPublicly);
  if (weak.length && blWriters.length && blReaders.some((r) => r.service === 'gateway')) {
    for (const v of weak) {
      findings.push({
        level: 'warn',
        title: `Un token revocado (logout) sigue funcionando en las rutas que valida ${v.where}`,
        detail:
          `${blWriters.map((w) => w.service).join(', ')} escribe bl:<jti> en Redis al hacer logout, pero solo el gateway lo lee y solo en rutas ` +
          `protegidas. Estas rutas están marcadas como públicas en el gateway y las valida ${v.guard} (${v.file}), que comprueba la firma pero no la blocklist. ` +
          `Hasta que expire el access token (ACCESS_TTL), un token cerrado puede usarlas: ${v.scope.join(', ')}. ` +
          `Algunas emiten un access token nuevo (cambiar/crear perfil).`,
        fix: `Hacer que ${v.guard} consulte el puerto TokenBlocklist (ya existe en identity) antes de aceptar el token.`,
        refs: v.scope,
      });
    }
  }
  if (devLiteral) {
    findings.push({
      level: 'info',
      title: `${secretKey} de desarrollo en docker-compose.yml`,
      detail:
        `El valor está escrito en el compose (marcado DEV ONLY por el propio archivo) y se comparte entre ${holders.map((h) => h.name).join(' y ')}. ` +
        `Con ${algorithm} (clave simétrica) cualquier servicio que tenga el secreto puede además firmar tokens. El código ya declara el TODO de migrar a RS256.`,
      fix: 'En producción: secreto desde un gestor de secretos y RS256 (identity firma con la privada; el gateway solo lleva la pública).',
    });
  }
  const exposed = services.filter(
    (s) => s.ports.some((p) => p.devOnly) && consumers.some((c) => c.service === s.name),
  );
  if (exposed.length) {
    findings.push({
      level: 'info',
      title: 'En desarrollo, los servicios que confían en cabeceras de identidad tienen el puerto publicado',
      detail:
        `${exposed.map((s) => `${s.name} (:${s.ports.find((p) => p.devOnly).host})`).join(', ')} se pueden llamar directo, sin pasar por el gateway: ` +
        `quien llegue ahí puede enviar su propio x-profile-id / x-user-id. En producción solo nginx está expuesto.`,
      fix: 'Está bien en desarrollo (docker-compose.override.yml). Verificar que el despliegue use solo docker-compose.yml.',
    });
  }
  if (failOpen) {
    findings.push({
      level: 'info',
      title: 'Si Redis cae, la blocklist y el rate limit dejan pasar (fail-open)',
      detail: 'Decisión explícita en el código: se prioriza disponibilidad. La ventana de riesgo la acota el TTL corto del access token.',
      fix: null,
    });
  }

  /* --- TTL ---------------------------------------------------------------- */
  const issuer = signers[0]?.service;
  const issuerEnv = compose.find((s) => s.name === issuer)?.env ?? [];
  const ttl = {
    access: issuerEnv.find((e) => e.key === 'ACCESS_TTL')?.rawValue ?? null,
    refresh: issuerEnv.find((e) => e.key === 'REFRESH_TTL')?.rawValue ?? null,
  };

  return {
    security: {
      secret: {
        key: secretKey,
        holders: holders.map((h) => h.name),
        shared,
        devLiteral,
        algorithm,
        algorithms: algs,
      },
      signers,
      verifiers,
      ttl,
      claims: {
        emitted,
        readByGateway: readByGateway.map((c) => c.name),
        headerFromClaim: fromClaim,
      },
      headers: {
        stripped,
        injected,
        removesAuthorization,
        consumers,
      },
      blocklist: {
        prefix: 'bl:',
        writers: blWriters,
        readers: blReaders,
        failOpen,
        purpose: firstSentence(bl[0]?.purpose ?? ''),
      },
      validators,
      findings,
    },
    sources: [...sources],
  };
}
