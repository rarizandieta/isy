import path from 'node:path';
import { ROOT, exists, firstSentence, read, rel } from '../util.js';

const GATEWAY_SRC = path.join(ROOT, 'backend', 'gateway', 'src');

/** Tabla de enrutado del gateway (src/proxy/service-routes.ts). */
export function collectGatewayRoutes() {
  const file = path.join(GATEWAY_SRC, 'proxy', 'service-routes.ts');
  if (!exists(file)) return { routes: [], sources: [] };
  const text = read(file);

  const re =
    /\{\s*((?:\/\/[^\n]*\n\s*)*)name:\s*'([^']+)',\s*target:\s*env\.(\w+)\s*\?\?\s*'([^']+)',\s*(?:\/\/[^\n]*\n\s*)*prefixes:\s*\[([^\]]*)\],\s*(?:\/\/[^\n]*\n\s*)*protected:\s*(true|false)/g;

  const routes = [...text.matchAll(re)].map((m) => {
    const target = new URL(m[4]);
    return {
      name: m[2],
      targetEnv: m[3],
      targetHost: target.hostname,
      targetPort: target.port || null,
      prefixes: [...m[5].matchAll(/'([^']+)'/g)].map((x) => x[1]),
      protected: m[6] === 'true',
      // Todos los comentarios `//` del bloque (antes y entre campos) explican la ruta.
      note: [...m[0].matchAll(/^\s*\/\/\s?(.*)$/gm)]
        .map((c) => c[1].trim())
        .filter(Boolean)
        .join(' ')
        .slice(0, 420),
    };
  });
  return { routes, sources: [rel(file)] };
}

/**
 * Pasos del pipeline del gateway, leídos de los comentarios numerados de
 * main.ts ("// 1) ...", con líneas de continuación "//    ...").
 */
export function collectGatewayPipeline() {
  const file = path.join(GATEWAY_SRC, 'main.ts');
  if (!exists(file)) return { pipeline: [], sources: [] };
  const lines = read(file).split('\n');

  const pipeline = [];
  for (let i = 0; i < lines.length; i++) {
    const m = lines[i].match(/^\s*\/\/\s*(\d+)\)\s*(.+)$/);
    if (!m) continue;
    let text = m[2].trim();
    for (let j = i + 1; j < lines.length; j++) {
      const cont = lines[j].match(/^\s*\/\/\s{2,}(\S.*)$/);
      if (!cont) break;
      text += ` ${cont[1].trim()}`;
    }
    pipeline.push({ n: Number(m[1]), text });
  }
  return { pipeline, sources: [rel(file)] };
}
