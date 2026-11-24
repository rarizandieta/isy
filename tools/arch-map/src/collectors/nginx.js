import path from 'node:path';
import { ROOT, exists, matchClose, read, rel } from '../util.js';

/** Lee infra/nginx/nginx.conf: puertos que escucha y a dónde reenvía cada location. */
export function collectNginx() {
  const file = path.join(ROOT, 'infra', 'nginx', 'nginx.conf');
  if (!exists(file)) return { servers: [], sources: [] };
  const text = read(file).replace(/^\s*#.*$/gm, '');

  const servers = [];
  for (const m of text.matchAll(/\bserver\s*\{/g)) {
    const open = m.index + m[0].length - 1;
    const body = text.slice(open + 1, matchClose(text, open));

    const listen = body.match(/listen\s+(\d+)(\s+ssl)?/);
    const redirect = body.match(/return\s+(30\d)\s+([^;]+);/);
    const locations = [];
    for (const l of body.matchAll(/location\s+([^\s{]+)\s*\{/g)) {
      const lo = l.index + l[0].length - 1;
      const lbody = body.slice(lo + 1, matchClose(body, lo));
      const proxy = lbody.match(/proxy_pass\s+https?:\/\/([\w.-]+):?(\d+)?(\/[^;]*)?;/);
      if (proxy) {
        locations.push({
          path: l[1],
          upstream: proxy[1],
          port: proxy[2] ?? null,
          rewrite: proxy[3] ?? '',
        });
      }
    }
    servers.push({
      port: listen?.[1] ?? null,
      tls: Boolean(listen?.[2]),
      redirectsTo: redirect ? { status: redirect[1], to: redirect[2].trim() } : null,
      locations,
    });
  }
  return { servers, sources: [rel(file)] };
}
