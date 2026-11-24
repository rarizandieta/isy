import path from 'node:path';
import { ROOT, exists, firstSentence, matchClose, read, rel, splitTop, walk } from '../util.js';

/* -------------------------------------------------------------------------- */
/* Drizzle (identity)                                                         */
/* -------------------------------------------------------------------------- */

function parseDrizzleColumns(body, enums) {
  const re = /^[ \t]*(\w+):\s*(\w+)\('([^']+)'/gm;
  const found = [...body.matchAll(re)];
  return found.map((m, i) => {
    const chunk = body.slice(m.index, found[i + 1]?.index ?? body.length);
    const fn = m[2];
    const length = chunk.match(/length:\s*(\d+)/)?.[1];
    const fk = chunk.match(/\.references\(\(\)\s*=>\s*(\w+)\.(\w+)/);
    const enumDef = enums[fn];
    const pk = /\.primaryKey\(\)/.test(chunk);
    return {
      key: m[1],
      name: m[3],
      type: enumDef ? enumDef.name : length ? `${fn}(${length})` : fn,
      isEnum: Boolean(enumDef),
      pk,
      nullable: !pk && !/\.notNull\(\)/.test(chunk),
      unique: /\.unique\(\)/.test(chunk),
      fkVar: fk ? { table: fk[1], column: fk[2] } : null,
    };
  });
}

function parseDrizzle(file) {
  const text = read(file);

  const enums = {};
  for (const m of text.matchAll(/export const (\w+) = pgEnum\('([^']+)',\s*\[([^\]]*)\]/g)) {
    enums[m[1]] = { name: m[2], values: [...m[3].matchAll(/'([^']+)'/g)].map((x) => x[1]) };
  }

  let auditCols = [];
  const auditIdx = text.indexOf('const auditColumns = {');
  if (auditIdx >= 0) {
    const open = text.indexOf('{', auditIdx);
    auditCols = parseDrizzleColumns(text.slice(open + 1, matchClose(text, open)), enums);
  }

  const tables = [];
  for (const m of text.matchAll(/export const (\w+) = pgTable\(\s*'([^']+)',\s*\{/g)) {
    const open = m.index + m[0].length - 1;
    const body = text.slice(open + 1, matchClose(text, open));
    const cols = parseDrizzleColumns(body, enums);
    if (/\.\.\.auditColumns/.test(body)) cols.push(...auditCols);
    tables.push({ varName: m[1], name: m[2], cols });
  }

  const byVar = Object.fromEntries(tables.map((t) => [t.varName, t]));
  const result = tables.map((t) => ({
    name: t.name,
    varName: t.varName,
    columns: t.cols.map((c) => ({
      name: c.name,
      type: c.type,
      pk: c.pk,
      nullable: c.nullable,
      unique: c.unique,
      isEnum: c.isEnum,
    })),
    fks: t.cols
      .filter((c) => c.fkVar && byVar[c.fkVar.table])
      .map((c) => {
        const target = byVar[c.fkVar.table];
        const targetCol = target.cols.find((x) => x.key === c.fkVar.column);
        return { column: c.name, refTable: target.name, refColumn: targetCol?.name ?? 'id' };
      }),
    hasEntity: true,
  }));

  return {
    tables: result,
    enums: Object.values(enums).map((e) => ({ name: e.name, values: e.values })),
  };
}

/* -------------------------------------------------------------------------- */
/* TypeORM (ministores) — fuente de verdad: migraciones SQL                    */
/* -------------------------------------------------------------------------- */

const TYPE_END =
  /\s+(?:NOT NULL|NULL|DEFAULT|PRIMARY KEY|REFERENCES|UNIQUE|GENERATED|CHECK|CONSTRAINT)\b/i;

function parseColumnDef(name, rest, enumNames) {
  const clean = rest.replace(/\s+/g, ' ').trim();
  const cut = clean.search(TYPE_END);
  const type = (cut < 0 ? clean : clean.slice(0, cut)).trim().toLowerCase();
  const pk = /PRIMARY KEY/i.test(clean);
  const ref = clean.match(/REFERENCES\s+(\w+)\s*\(\s*(\w+)\s*\)/i);
  return {
    column: {
      name,
      type,
      pk,
      nullable: !pk && !/NOT NULL/i.test(clean),
      unique: /\bUNIQUE\b/i.test(clean),
      isEnum: enumNames.has(type),
    },
    fk: ref ? { column: name, refTable: ref[1], refColumn: ref[2] } : null,
  };
}

function parseMigrationsDir(dir) {
  const files = walk(dir, (f) => f.endsWith('.ts')).sort();
  const tables = new Map();
  const enums = new Map();

  const applyStatement = (stmt) => {
    const sql = stmt.trim();
    if (!sql) return;

    let m = sql.match(/^CREATE TYPE\s+(\w+)\s+AS ENUM\s*\(([^)]*)\)/i);
    if (m) {
      enums.set(m[1], [...m[2].matchAll(/'([^']+)'/g)].map((x) => x[1]));
      return;
    }

    m = sql.match(/^CREATE TABLE\s+(?:IF NOT EXISTS\s+)?(\w+)\s*\(([\s\S]*)\)\s*$/i);
    if (m) {
      const table = { name: m[1], columns: [], fks: [], hasEntity: false };
      const enumNames = new Set(enums.keys());
      for (const part of splitTop(m[2])) {
        const flat = part.replace(/\s+/g, ' ');
        const fkC = flat.match(
          /^(?:CONSTRAINT \w+ )?FOREIGN KEY\s*\((\w+)\)\s*REFERENCES\s+(\w+)\s*\((\w+)\)/i,
        );
        if (fkC) {
          table.fks.push({ column: fkC[1], refTable: fkC[2], refColumn: fkC[3] });
          continue;
        }
        const pkC = flat.match(/^(?:CONSTRAINT \w+ )?PRIMARY KEY\s*\(([^)]+)\)/i);
        if (pkC) {
          const cols = pkC[1].split(',').map((c) => c.trim());
          for (const c of table.columns) if (cols.includes(c.name)) c.pk = true;
          continue;
        }
        if (/^(CONSTRAINT|UNIQUE|CHECK|EXCLUDE)\b/i.test(flat)) continue;
        const def = flat.match(/^(\w+)\s+(.+)$/);
        if (!def) continue;
        const { column, fk } = parseColumnDef(def[1], def[2], enumNames);
        table.columns.push(column);
        if (fk) table.fks.push(fk);
      }
      tables.set(table.name, table);
      return;
    }

    m = sql.match(/^ALTER TABLE\s+(?:IF EXISTS\s+)?(\w+)\s+([\s\S]+)$/i);
    if (m) {
      const table = tables.get(m[1]);
      if (!table) return;
      const enumNames = new Set(enums.keys());
      for (const part of splitTop(m[2])) {
        const flat = part.replace(/\s+/g, ' ');
        let a = flat.match(/^ADD COLUMN\s+(?:IF NOT EXISTS\s+)?(\w+)\s+(.+)$/i);
        if (a) {
          const { column, fk } = parseColumnDef(a[1], a[2], enumNames);
          table.columns = table.columns.filter((c) => c.name !== column.name).concat(column);
          if (fk) table.fks.push(fk);
          continue;
        }
        a = flat.match(/^DROP COLUMN\s+(?:IF EXISTS\s+)?(\w+)/i);
        if (a) {
          table.columns = table.columns.filter((c) => c.name !== a[1]);
          table.fks = table.fks.filter((f) => f.column !== a[1]);
          continue;
        }
        a = flat.match(/^ALTER COLUMN\s+(\w+)\s+(DROP|SET) NOT NULL/i);
        if (a) {
          const col = table.columns.find((c) => c.name === a[1]);
          if (col) col.nullable = a[2].toUpperCase() === 'DROP';
          continue;
        }
        a = flat.match(
          /^ADD CONSTRAINT\s+\w+\s+FOREIGN KEY\s*\((\w+)\)\s*REFERENCES\s+(\w+)\s*\((\w+)\)/i,
        );
        if (a) table.fks.push({ column: a[1], refTable: a[2], refColumn: a[3] });
      }
      return;
    }

    m = sql.match(/^DROP TABLE\s+(?:IF EXISTS\s+)?(\w+)/i);
    if (m) tables.delete(m[1]);
  };

  for (const file of files) {
    const text = read(file);
    const upStart = text.indexOf('async up(');
    const downStart = text.indexOf('async down(');
    const up = text.slice(upStart < 0 ? 0 : upStart, downStart > upStart ? downStart : text.length);
    for (const q of up.matchAll(/queryRunner\.query\(\s*`([\s\S]*?)`/g)) {
      for (const stmt of q[1].split(/;\s*(?:\n|$)/)) applyStatement(stmt);
    }
  }

  return {
    tables: [...tables.values()],
    enums: [...enums.entries()].map(([name, values]) => ({ name, values })),
    migrations: files.map((f) => path.basename(f)),
  };
}

/** Entidades TypeORM: clase -> tabla, y qué entidades registra cada conexión. */
function parseTypeormEntities(serviceDir) {
  const srcDir = path.join(ROOT, serviceDir, 'src');
  const tableByClass = {};
  for (const f of walk(srcDir, (x) => x.endsWith('.entity.ts'))) {
    const text = read(f);
    const m = text.match(/@Entity\(\{\s*name:\s*'([^']+)'[\s\S]*?export class (\w+)/);
    if (m) tableByClass[m[2]] = m[1];
  }

  const connections = {};
  const appModule = path.join(srcDir, 'app.module.ts');
  if (exists(appModule)) {
    const text = read(appModule);
    for (const chunk of text.split('TypeOrmModule.forRootAsync').slice(1)) {
      const envKey = chunk.match(/getOrThrow<string>\('(\w+)'\)/)?.[1];
      const ents = chunk.match(/entities:\s*\[([^\]]*)\]/)?.[1];
      if (!envKey || !ents) continue;
      connections[envKey] = ents
        .split(',')
        .map((s) => s.trim())
        .filter(Boolean)
        .map((cls) => tableByClass[cls])
        .filter(Boolean);
    }
  }
  return connections;
}

/* -------------------------------------------------------------------------- */
/* Orquestación                                                                */
/* -------------------------------------------------------------------------- */

/**
 * Descubre las bases de datos a partir de las variables *DATABASE_URL de cada
 * servicio en docker-compose y lee su esquema desde el código (Drizzle o
 * migraciones TypeORM).
 */
export function collectDatabases(composeServices) {
  const databases = [];
  const warnings = [];
  const sources = [];

  for (const svc of composeServices) {
    if (!svc.buildContext) continue;
    const dbEnvs = svc.env
      .filter((e) => /DATABASE_URL$/.test(e.key))
      .map((e) => {
        const m = e.rawValue.match(/^postgres(?:ql)?:\/\/[^/]*@([\w.-]+)(?::\d+)?\/(\w+)/);
        return m ? { envKey: e.key, host: m[1], db: m[2] } : null;
      })
      .filter(Boolean);
    if (dbEnvs.length === 0) continue;

    const serviceDir = path.join(ROOT, svc.buildContext);
    const drizzleSchema = path.join(serviceDir, 'src', 'database', 'schema.ts');

    if (exists(drizzleSchema)) {
      const parsed = parseDrizzle(drizzleSchema);
      const first = dbEnvs[0];
      databases.push({
        id: first.db,
        service: svc.name,
        host: first.host,
        envKey: first.envKey,
        orm: 'Drizzle',
        ...parsed,
        migrations: walk(path.join(serviceDir, 'drizzle'), (f) => f.endsWith('.sql')).map((f) =>
          path.basename(f),
        ),
      });
      sources.push(rel(drizzleSchema));
      continue;
    }

    // TypeORM: cada *-data-source.ts declara su variable de entorno y su carpeta de migraciones.
    const folderByEnv = {};
    for (const ds of walk(path.join(serviceDir, 'src', 'database'), (f) => f.endsWith('-data-source.ts'))) {
      const text = read(ds);
      const envKey = text.match(/process\.env\.(\w+)/)?.[1];
      const folder = text.match(/migrations\/(\w+)\//)?.[1];
      if (envKey && folder) folderByEnv[envKey] = folder;
    }
    const entityTables = parseTypeormEntities(svc.buildContext);

    for (const db of dbEnvs) {
      const folder = folderByEnv[db.envKey];
      if (!folder) {
        warnings.push(`No encontré carpeta de migraciones para ${svc.name}.${db.envKey}.`);
        continue;
      }
      const dir = path.join(serviceDir, 'src', 'database', 'migrations', folder);
      const parsed = parseMigrationsDir(dir);
      const withEntity = new Set(entityTables[db.envKey] ?? []);
      for (const t of parsed.tables) t.hasEntity = withEntity.has(t.name);
      for (const name of withEntity) {
        if (!parsed.tables.some((t) => t.name === name)) {
          warnings.push(`La entidad de "${name}" (${svc.name}) no tiene tabla en las migraciones de ${db.db}.`);
        }
      }
      databases.push({
        id: db.db,
        service: svc.name,
        host: db.host,
        envKey: db.envKey,
        orm: 'TypeORM',
        ...parsed,
      });
      sources.push(rel(dir));
    }
  }

  // Validación: FKs que apuntan a tablas inexistentes dentro de la misma base.
  for (const db of databases) {
    const names = new Set(db.tables.map((t) => t.name));
    for (const t of db.tables) {
      for (const fk of t.fks) {
        if (!names.has(fk.refTable)) {
          warnings.push(`FK ${db.id}.${t.name}.${fk.column} apunta a "${fk.refTable}", que no existe.`);
        }
      }
    }
  }

  return { databases, warnings, sources };
}

export { firstSentence };
