import path from 'node:path';
import { ROOT, exists, firstSentence, read, rel, walk } from '../util.js';

const HTTP = /@(Get|Post|Put|Patch|Delete)\(\s*(?:'([^']*)')?\s*\)/g;

const joinPath = (...parts) =>
  '/' + parts.flatMap((p) => String(p ?? '').split('/')).filter(Boolean).join('/');

/** Último comentario JSDoc o `//` pegado justo antes de `idx` (ignorando decoradores). */
export function docBefore(text, idx) {
  const before = text.slice(Math.max(0, idx - 900), idx);
  // Quita decoradores de una línea entre el comentario y el endpoint.
  const trimmed = before.replace(/(\s*@\w+\([^)]*\)\s*)+$/s, '\n');
  const block = trimmed.match(/\/\*\*([\s\S]*?)\*\/\s*$/);
  if (block) return firstSentence(block[1]);
  const lines = trimmed.trimEnd().split('\n');
  const comment = [];
  for (let i = lines.length - 1; i >= 0 && /^\s*\/\/(?!\s*IMPORTANTE)/.test(lines[i]); i--) {
    comment.unshift(lines[i]);
  }
  return firstSentence(comment.join('\n'));
}

/** Endpoints HTTP declarados en los controllers NestJS de un servicio. */
export function collectEndpoints(serviceName, serviceDir) {
  const files = walk(
    path.join(ROOT, serviceDir, 'src'),
    (f) => f.endsWith('.controller.ts') && !f.endsWith('.spec.ts'),
  );
  const endpoints = [];

  for (const file of files) {
    const text = read(file);
    const ctrl = text.match(/@Controller\(\s*(?:'([^']*)')?\s*\)/);
    if (!ctrl) continue;

    const classIdx = text.indexOf('export class', ctrl.index);
    const className = text.slice(classIdx).match(/export class (\w+)/)?.[1] ?? path.basename(file);
    const classGuard = text
      .slice(Math.max(0, ctrl.index - 250), classIdx)
      .match(/@UseGuards\(\s*(\w+)/)?.[1];

    const matches = [...text.matchAll(HTTP)].filter((m) => m.index > classIdx);
    matches.forEach((m, i) => {
      const next = matches[i + 1]?.index ?? text.length;
      const body = text.slice(m.index, next);

      // Guard del método: justo antes del decorador HTTP (sin cruzar el método previo).
      const prevEnd = i === 0 ? classIdx : matches[i - 1].index;
      const window = text.slice(prevEnd, m.index);
      const afterPrev = window.slice(Math.max(0, window.lastIndexOf('\n  }')));
      const methodGuard = afterPrev.match(/@UseGuards\(\s*(\w+)/)?.[1];

      const handler = body.match(/\n {2}(?:async\s+)?([A-Za-z_]\w*)\s*\(/)?.[1] ?? '';

      endpoints.push({
        service: serviceName,
        method: m[1].toUpperCase(),
        path: joinPath(ctrl[1], m[2]),
        controller: className,
        handler,
        doc: docBefore(text, m.index),
        serviceGuard: methodGuard ?? classGuard ?? null,
        usesProfile: /x-profile-id/.test(body),
        file: rel(file),
      });
    });
  }
  return endpoints;
}

/** Rutas de archivos estáticos (`useStaticAssets` con prefix) en main.ts. */
export function collectStaticAssets(serviceName, serviceDir) {
  const file = path.join(ROOT, serviceDir, 'src', 'main.ts');
  const text = exists(file) ? read(file) : '';
  const prefix = text.match(/useStaticAssets\([^)]*?\{[^}]*prefix:\s*'([^']+)'/s)?.[1];
  if (!prefix) return [];
  return [
    {
      service: serviceName,
      method: 'GET',
      path: `${prefix.replace(/\/$/, '')}/*`,
      controller: 'useStaticAssets',
      handler: '(archivos estáticos)',
      doc: 'Sirve los archivos del volumen de media (imágenes) directamente.',
      serviceGuard: null,
      usesProfile: false,
      file: rel(file),
    },
  ];
}

/** ¿El pathname cae bajo alguno de los prefijos? (misma regla que el gateway). */
export function pathMatchesPrefix(pathname, prefixes) {
  return prefixes.some((p) => pathname === p || pathname.startsWith(`${p}/`));
}
