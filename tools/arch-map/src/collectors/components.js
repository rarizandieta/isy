import path from 'node:path';
import { ROOT, exists, firstSentence, matchClose, read, rel, walk } from '../util.js';
import { docBefore } from './controllers.js';

/**
 * "Por dentro" de cada servicio: clases (controllers, servicios, puertos,
 * adaptadores, guards), cómo se inyectan entre sí, qué módulo Nest las agrupa y
 * qué operaciones (R/C/U/D) hacen sobre cada tabla.
 */

const SKIP_FILE =
  /(\.dto\.ts|\.enums\.ts|\.errors\.ts|\.constants\.ts|data-source\.ts|env\.validation\.ts|domain-error\.ts|migrate\.ts)$/;

/** Divide por comas de primer nivel respetando (), {} y []. */
function splitTopAny(str) {
  const parts = [];
  let depth = 0;
  let cur = '';
  for (const ch of str) {
    if ('([{'.includes(ch)) depth++;
    if (')]}'.includes(ch)) depth--;
    if (ch === ',' && depth === 0) {
      parts.push(cur);
      cur = '';
    } else cur += ch;
  }
  if (cur.trim()) parts.push(cur);
  return parts.map((p) => p.trim()).filter(Boolean);
}

/* ----------------------------- Módulos Nest ------------------------------ */

function arrayOf(body, key) {
  const m = body.match(new RegExp(`\\b${key}:\\s*\\[`));
  if (!m) return [];
  const start = m.index + m[0].length - 1;
  const end = matchClose(body, start, '[', ']');
  return splitTopAny(body.slice(start + 1, end));
}

function parseModules(files) {
  const modules = [];
  for (const file of files) {
    const text = read(file);
    const idx = text.indexOf('@Module(');
    if (idx < 0) continue;
    const open = idx + '@Module'.length;
    const close = matchClose(text, open, '(', ')');
    const body = text.slice(open + 1, close);
    const name = text.slice(close).match(/export class (\w+)/)?.[1];
    if (!name) continue;

    const providers = [];
    const bindings = [];
    for (const entry of arrayOf(body, 'providers')) {
      if (entry.startsWith('{')) {
        const provide = entry.match(/provide:\s*(\w+)/)?.[1];
        const useClass = entry.match(/useClass:\s*(\w+)/)?.[1];
        if (provide && useClass) {
          bindings.push({ token: provide, impl: useClass });
          providers.push(useClass);
        } else if (provide) providers.push(provide);
      } else providers.push(entry.match(/^\w+/)?.[0]);
    }

    const imports = [];
    const featureEntities = [];
    for (const entry of arrayOf(body, 'imports')) {
      const mod = entry.match(/^[\w.]+/)?.[0];
      if (!mod) continue;
      imports.push(mod);
      if (/forFeature/.test(entry)) {
        for (const e of entry.matchAll(/\b(\w+Entity)\b/g)) featureEntities.push(e[1]);
      }
    }

    modules.push({
      name,
      file: rel(file),
      imports,
      controllers: arrayOf(body, 'controllers'),
      providers: providers.filter(Boolean),
      exports: arrayOf(body, 'exports'),
      bindings,
      featureEntities: [...new Set(featureEntities)],
    });
  }
  return modules;
}

/* -------------------------------- Clases --------------------------------- */

const CLASS_RE =
  /export\s+(abstract\s+)?class\s+(\w+)(?:\s+extends\s+([\w.]+))?(?:\s+implements\s+([\w\s,.]+?))?\s*\{/g;

function parseClasses(file) {
  const text = read(file);
  const out = [];
  for (const m of text.matchAll(CLASS_RE)) {
    const open = m.index + m[0].length - 1;
    const close = matchClose(text, open);
    const pre = text.slice(Math.max(0, m.index - 500), m.index);
    const seg = pre.slice(pre.lastIndexOf('\n}') + 1);
    out.push({
      name: m[2],
      isAbstract: Boolean(m[1]),
      extends: m[3] ?? null,
      implements: (m[4] ?? '').split(',').map((s) => s.trim()).filter(Boolean),
      decorators: [...seg.matchAll(/@(Controller|Injectable|Module|Entity|Catch)\b/g)].map((d) => d[1]),
      body: text.slice(open + 1, close),
      doc: docBefore(text, m.index),
      file,
      fileText: text,
    });
  }
  return out;
}

function methodsOf(cls) {
  if (cls.isAbstract) {
    return [...cls.body.matchAll(/abstract\s+(?:readonly\s+)?(\w+)/g)].map((m) => m[1]).slice(0, 40);
  }
  return [
    ...cls.body.matchAll(/^ {2}(?:(?:public|async|static|override)\s+)*(?!private|protected|constructor)([a-z]\w*)\s*[(<]/gm),
  ]
    .map((m) => m[1])
    .filter((n) => !['if', 'for', 'while', 'switch', 'return'].includes(n))
    .slice(0, 40);
}

function constructorParams(cls) {
  const idx = cls.body.indexOf('constructor(');
  if (idx < 0) return [];
  const open = idx + 'constructor'.length;
  const close = matchClose(cls.body, open, '(', ')');
  return splitTopAny(cls.body.slice(open + 1, close)).map((p) => ({
    repoEntity: p.match(/@InjectRepository\(\s*(\w+)/)?.[1] ?? null,
    token: p.match(/@Inject\(\s*(\w+)\s*\)/)?.[1] ?? null,
    prop: p.match(/(?:private|public|protected)\s+(?:readonly\s+)?(\w+)/)?.[1] ?? null,
    type: p.match(/:\s*([A-Za-z_][\w.]*)/)?.[1] ?? null,
  }));
}

/* ----------------------------- Operaciones R/C/U/D ------------------------ */

const TYPEORM_OPS = {
  find: 'R', findOne: 'R', findBy: 'R', findOneBy: 'R', findAndCount: 'R', count: 'R', countBy: 'R',
  exist: 'R', exists: 'R', query: 'R', save: 'CU', insert: 'C', upsert: 'CU', update: 'U',
  delete: 'D', remove: 'D', softDelete: 'D', softRemove: 'D',
};

function typeormOps(body, prop) {
  const ops = new Set();
  for (const m of body.matchAll(new RegExp(`this\\.${prop}\\.(\\w+)\\(`, 'g'))) {
    if (m[1] === 'createQueryBuilder') {
      const tail = body.slice(m.index, m.index + 400);
      const w = tail.match(/\.(insert|update|delete)\(\)/);
      ops.add(w ? { insert: 'C', update: 'U', delete: 'D' }[w[1]] : 'R');
    } else for (const ch of TYPEORM_OPS[m[1]] ?? '') ops.add(ch);
  }
  return ops;
}

function drizzleOps(text, v) {
  const ops = new Set();
  if (new RegExp(`\\.insert\\(\\s*${v}\\b`).test(text)) ops.add('C');
  if (new RegExp(`\\.update\\(\\s*${v}\\b`).test(text)) ops.add('U');
  if (new RegExp(`\\.delete\\(\\s*${v}\\b`).test(text)) ops.add('D');
  if (new RegExp(`(?:from|[Jj]oin)\\(\\s*${v}\\b`).test(text)) ops.add('R');
  if (!ops.size) ops.add('R');
  return ops;
}

const ORDER = ['C', 'R', 'U', 'D'];
const sortOps = (set) => ORDER.filter((o) => set.has(o));

/* ------------------------------ Librerías --------------------------------- */

const LIB_HINTS = [
  { re: /from\s+'bcrypt(?:js)?'/, id: 'bcrypt', label: 'bcrypt', note: 'Hash de contraseñas' },
  { re: /from\s+'@nestjs\/jwt'/, id: 'nestjwt', label: '@nestjs/jwt', note: 'Firma y verifica el JWT (HS256) con JWT_SECRET' },
  { re: /from\s+'jsonwebtoken'/, id: 'jsonwebtoken', label: 'jsonwebtoken', note: 'Verifica la firma del JWT (HS256) con JWT_SECRET' },
  { re: /from\s+'sharp'/, id: 'sharp', label: 'sharp', note: 'Procesa y redimensiona imágenes' },
  { re: /from\s+'node:fs(?:\/promises)?'|from\s+'fs(?:\/promises)?'/, id: 'fs', label: 'Disco', note: 'Lee/escribe archivos en el volumen de media' },
];

/* --------------------------- Construcción del grafo ----------------------- */

function kindOf(cls, portNames) {
  if (cls.decorators.includes('Controller')) return 'controller';
  if (/Guard$/.test(cls.name) || /\.guard\.ts$/.test(cls.file)) return 'guard';
  if (cls.decorators.includes('Catch') || /\.filter\.ts$/.test(cls.file)) return 'filter';
  if (cls.decorators.includes('Entity')) return 'entity';
  if (cls.isAbstract) return 'port';
  if (cls.extends && portNames.has(cls.extends)) {
    return /[\\/]application[\\/]/.test(cls.file) ? 'service' : 'adapter';
  }
  if (cls.decorators.includes('Injectable')) return 'service';
  return null;
}

export function collectComponents({ services, databases, endpoints, redisUsage, gatewayPipeline, gatewayRoutes }) {
  const result = {};
  const sources = [];

  for (const svc of services) {
    const srcDir = path.join(ROOT, svc.buildContext, 'src');
    const files = walk(srcDir, (f) => f.endsWith('.ts') && !f.endsWith('.spec.ts'));
    const serviceDbs = databases.filter((d) => d.service === svc.name);

    const modules = parseModules(files);
    const classes = files.filter((f) => !SKIP_FILE.test(f.replaceAll('\\', '/'))).flatMap(parseClasses);
    const portNames = new Set(classes.filter((c) => c.isAbstract && !c.decorators.length).map((c) => c.name));

    // Mapa entidad TypeORM -> tabla.
    const tableByEntity = {};
    for (const c of classes) {
      const t = c.fileText.match(/@Entity\(\{\s*name:\s*'([^']+)'/)?.[1];
      if (c.decorators.includes('Entity') && t) tableByEntity[c.name] = t;
    }

    const nodes = [];
    const edges = [];
    const byName = {};
    const addNode = (n) => {
      if (!byName[n.id]) {
        byName[n.id] = n;
        nodes.push(n);
      }
      return byName[n.id];
    };
    const addEdge = (e) => {
      const key = `${e.from}>${e.to}:${e.kind}`;
      const found = edges.find((x) => x.key === key);
      if (found) {
        if (e.ops) found.ops = sortOps(new Set([...(found.ops ?? []), ...e.ops]));
        return;
      }
      edges.push({ key, ...e });
    };

    const classNode = {};
    for (const c of classes) {
      const kind = kindOf(c, portNames);
      if (!kind || kind === 'entity') continue; // las entidades se muestran como tablas
      if (/^Health/.test(c.name)) continue;
      const mod = modules.find(
        (m) => m.controllers.includes(c.name) || m.providers.includes(c.name) || m.bindings.some((b) => b.token === c.name),
      );
      classNode[c.name] = addNode({
        id: `${svc.name}:${c.name}`,
        name: c.name,
        kind,
        file: rel(c.file),
        module: mod?.name ?? null,
        doc: c.doc,
        extends: c.extends,
        methods: methodsOf(c),
        endpoints: kind === 'controller' ? endpoints.filter((e) => e.service === svc.name && e.controller === c.name).length : undefined,
      });
    }

    const redisFor = (file) => redisUsage.filter((u) => u.file === rel(file));
    const ensureTable = (db, tableName, entity) => {
      const id = `table:${db.id}.${tableName}`;
      return addNode({ id, name: tableName, kind: 'table', db: db.id, entity: entity ?? null, file: null, module: null, doc: '', methods: [] });
    };

    for (const c of classes) {
      const node = classNode[c.name];
      if (!node) continue;
      const params = constructorParams(c);

      // Inyección de dependencias.
      for (const p of params) {
        if (p.repoEntity) {
          const tableName = tableByEntity[p.repoEntity];
          const db = serviceDbs.find((d) => d.tables.some((t) => t.name === tableName));
          if (tableName && db) {
            const ops = p.prop ? typeormOps(c.body, p.prop) : new Set();
            const t = ensureTable(db, tableName, p.repoEntity);
            addEdge({ from: node.id, to: t.id, kind: 'data', ops: sortOps(ops.size ? ops : new Set(['R'])) });
          }
        } else if (p.token === 'REDIS') {
          // se resuelve abajo con los usos reales de Redis
        } else if (p.type && classNode[p.type] && p.type !== c.name) {
          addEdge({ from: node.id, to: classNode[p.type].id, kind: 'inject' });
        }
        if (p.type === 'JwtService') {
          const hint = LIB_HINTS.find((l) => l.id === 'nestjwt');
          addNode({ id: `lib:${svc.name}:${hint.id}`, name: hint.label, kind: 'lib', doc: hint.note, file: null, module: null, methods: [] });
          addEdge({ from: node.id, to: `lib:${svc.name}:${hint.id}`, kind: 'lib' });
        }
      }

      // Guards declarados en el controller.
      if (node.kind === 'controller') {
        for (const g of c.fileText.matchAll(/@UseGuards\(\s*(\w+)/g)) {
          if (classNode[g[1]]) addEdge({ from: node.id, to: classNode[g[1]].id, kind: 'guards' });
        }
      }

      // Drizzle: tablas importadas desde schema.ts.
      for (const imp of c.fileText.matchAll(/import\s*\{([^}]+)\}\s*from\s*'[^']*\/schema\.js'/g)) {
        for (const raw of imp[1].split(',')) {
          const v = raw.trim().replace(/^type\s+/, '');
          for (const db of serviceDbs) {
            const table = db.tables.find((t) => t.varName === v);
            if (!table) continue;
            const t = ensureTable(db, table.name, null);
            addEdge({ from: node.id, to: t.id, kind: 'data', ops: sortOps(drizzleOps(c.fileText, v)) });
          }
        }
      }

      // Redis.
      if (/@Inject\(\s*REDIS\s*\)/.test(c.fileText)) {
        const usage = redisFor(c.file);
        addNode({ id: 'ext:redis', name: 'Redis', kind: 'redis', doc: 'Estado efímero compartido.', file: null, module: null, methods: [] });
        addEdge({
          from: node.id,
          to: 'ext:redis',
          kind: 'redis',
          label: usage.map((u) => `${u.prefix} ${u.access === 'escribe' ? 'W' : u.access === 'lee' ? 'R' : 'RW'}`).join(' '),
        });
      }

      // Librerías relevantes.
      for (const hint of LIB_HINTS) {
        if (hint.id === 'nestjwt') continue;
        if (hint.re.test(c.fileText)) {
          const id = `lib:${svc.name}:${hint.id}`;
          addNode({ id, name: hint.label, kind: 'lib', doc: hint.note, file: null, module: null, methods: [] });
          addEdge({ from: node.id, to: id, kind: 'lib' });
        }
      }
    }

    // Bindings puerto -> implementación (inversión de dependencias).
    for (const m of modules) {
      for (const b of m.bindings) {
        if (classNode[b.token] && classNode[b.impl]) {
          addEdge({ from: classNode[b.token].id, to: classNode[b.impl].id, kind: 'binds', label: 'implementado por' });
        }
      }
    }

    if (nodes.length) {
      result[svc.name] = {
        nodes,
        edges: edges.map(({ key, ...rest }) => rest),
        modules: modules.map((m) => ({
          name: m.name,
          file: m.file,
          imports: m.imports,
          controllers: m.controllers,
          providers: m.providers,
          exports: m.exports,
          bindings: m.bindings,
        })),
        style: 'nest',
      };
      sources.push(rel(srcDir));
    }
  }

  // Gateway: no usa clases de dominio; su "por dentro" es el pipeline de middlewares.
  const gw = services.find((s) => s.name === 'gateway');
  if (gw && gatewayPipeline?.length) {
    result.gateway = buildGatewayGraph(gw, gatewayPipeline, gatewayRoutes, redisUsage, sources);
  }

  return { components: result, sources };
}

function buildGatewayGraph(gw, pipeline, routes, redisUsage, sources) {
  const srcDir = path.join(ROOT, gw.buildContext, 'src');
  const mainFile = path.join(srcDir, 'main.ts');
  const main = exists(mainFile) ? read(mainFile) : '';
  sources.push(rel(srcDir));

  // Imports locales de main.ts: nombre -> archivo.
  const localImports = {};
  for (const m of main.matchAll(/import\s*\{([^}]+)\}\s*from\s*'(\.[^']+)'/g)) {
    const file = path.join(srcDir, m[2].replace(/\.js$/, '.ts'));
    for (const n of m[1].split(',').map((s) => s.trim().replace(/^type\s+/, '')).filter(Boolean)) {
      if (exists(file)) localImports[n] = file;
    }
  }

  const nodes = [];
  const edges = [];
  const seen = new Set();
  const add = (n) => {
    if (seen.has(n.id)) return;
    seen.add(n.id);
    nodes.push(n);
  };

  // Código de cada paso: del comentario "// N)" al siguiente.
  const lines = main.split('\n');
  const marks = lines
    .map((l, i) => ({ n: Number(l.match(/^\s*\/\/\s*(\d+)\)/)?.[1] ?? 0), i }))
    .filter((x) => x.n);

  pipeline.forEach((step, idx) => {
    const id = `gateway:step${step.n}`;
    const short = step.text.split(/[:(]/)[0].trim();
    add({ id, name: `${step.n}. ${short}`, kind: 'step', doc: step.text, file: rel(mainFile), module: null, methods: [] });
    if (idx > 0) edges.push({ from: `gateway:step${pipeline[idx - 1].n}`, to: id, kind: 'next' });

    const mark = marks.find((x) => x.n === step.n);
    const nextMark = marks.find((x) => x.n === step.n + 1);
    const code = mark ? lines.slice(mark.i, nextMark ? nextMark.i : mark.i + 40).join('\n') : '';

    for (const [name, file] of Object.entries(localImports)) {
      if (!new RegExp(`\\b${name}\\b`).test(code)) continue;
      const text = read(file);
      const fid = `gateway:${name}`;
      add({
        id: fid,
        name,
        kind: 'function',
        doc: firstSentence(text.match(/\/\*\*([\s\S]*?)\*\//)?.[1] ?? ''),
        file: rel(file),
        module: null,
        methods: [],
      });
      edges.push({ from: id, to: fid, kind: 'inject', label: 'usa' });

      const usage = redisUsage.filter((u) => u.file === rel(file));
      if (usage.length) {
        add({ id: 'ext:redis', name: 'Redis', kind: 'redis', doc: 'Estado efímero compartido.', file: null, module: null, methods: [] });
        edges.push({
          from: fid,
          to: 'ext:redis',
          kind: 'redis',
          label: usage.map((u) => `${u.prefix} ${u.access === 'escribe' ? 'W' : u.access === 'lee' ? 'R' : 'RW'}`).join(' '),
        });
      }
      if (/createServiceProxies|createProxyMiddleware/.test(text) || name === 'createServiceProxies') {
        for (const host of [...new Set(routes.map((r) => r.targetHost))]) {
          add({ id: `peer:${host}`, name: host, kind: 'peer', doc: `Microservicio ${host} (ver pestaña Sistema).`, file: null, module: null, methods: [] });
          edges.push({ from: fid, to: `peer:${host}`, kind: 'proxy', label: 'reenvía' });
        }
      }
    }

    if (/jwt\.verify\(/.test(code)) {
      add({ id: 'gateway:jsonwebtoken', name: 'jsonwebtoken', kind: 'lib', doc: 'Verifica la firma HS256 del access token con JWT_SECRET. No consulta a identity.', file: null, module: null, methods: [] });
      edges.push({ from: id, to: 'gateway:jsonwebtoken', kind: 'lib', label: 'verify HS256' });
    }
  });

  return { nodes, edges, modules: [], style: 'pipeline' };
}
