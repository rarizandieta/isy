import YAML from 'yaml';
import path from 'node:path';
import { ROOT, exists, maskEnv, read, rel } from '../util.js';

function normalizeEnv(environment) {
  if (!environment) return {};
  if (Array.isArray(environment)) {
    return Object.fromEntries(
      environment.map((line) => {
        const i = String(line).indexOf('=');
        return i < 0 ? [line, ''] : [line.slice(0, i), line.slice(i + 1)];
      }),
    );
  }
  return Object.fromEntries(Object.entries(environment).map(([k, v]) => [k, String(v ?? '')]));
}

function normalizePorts(ports = [], devOnly = false) {
  return ports.map((p) => {
    const [host, container] = String(p).split(':');
    return { host, container: container ?? host, devOnly };
  });
}

function dependsOn(dep) {
  if (!dep) return [];
  return Array.isArray(dep) ? dep : Object.keys(dep);
}

function classify(name, svc) {
  const image = String(svc.image ?? '');
  if (name === 'nginx' || image.startsWith('nginx')) return 'edge';
  if (image.startsWith('postgres')) return 'postgres';
  if (image.startsWith('redis')) return 'redis';
  if (image.startsWith('adminer')) return 'tool';
  if (name === 'gateway') return 'gateway';
  if (svc.build) return 'service';
  return 'other';
}

/**
 * Lee docker-compose.yml (+ docker-compose.override.yml, marcando lo que solo
 * existe en desarrollo) y devuelve los contenedores con su configuración.
 */
export function collectCompose() {
  const baseFile = path.join(ROOT, 'docker-compose.yml');
  const overrideFile = path.join(ROOT, 'docker-compose.override.yml');
  const base = YAML.parse(read(baseFile)) ?? {};
  const override = exists(overrideFile) ? (YAML.parse(read(overrideFile)) ?? {}) : {};

  const services = {};
  for (const [name, svc] of Object.entries(base.services ?? {})) {
    services[name] = { svc, ports: normalizePorts(svc.ports), devOnly: false, extraEnv: {} };
  }
  for (const [name, svc] of Object.entries(override.services ?? {})) {
    if (services[name]) {
      services[name].ports.push(...normalizePorts(svc.ports, true));
      services[name].extraEnv = normalizeEnv(svc.environment);
      services[name].overrideDepends = dependsOn(svc.depends_on);
    } else {
      services[name] = { svc, ports: normalizePorts(svc.ports, true), devOnly: true, extraEnv: {} };
    }
  }

  const list = Object.entries(services).map(([name, { svc, ports, devOnly, extraEnv, overrideDepends }]) => {
    const rawEnv = { ...normalizeEnv(svc.environment), ...extraEnv };
    const env = Object.entries(rawEnv).map(([key, value]) => ({ key, rawValue: value, ...maskEnv(key, value) }));
    const context = svc.build?.context ? path.resolve(ROOT, svc.build.context) : null;
    return {
      name,
      kind: classify(name, svc),
      image: svc.image ?? null,
      buildContext: context ? rel(context) : null,
      ports,
      devOnly,
      env,
      dependsOn: [...new Set([...dependsOn(svc.depends_on), ...(overrideDepends ?? [])])],
      volumes: (svc.volumes ?? []).map((v) => {
        const [source, target, mode] = String(v).split(':');
        return { source, target, readOnly: mode === 'ro', named: !/^[./]/.test(source) };
      }),
      healthcheck: Boolean(svc.healthcheck),
      networks: Array.isArray(svc.networks) ? svc.networks : Object.keys(svc.networks ?? {}),
    };
  });

  return {
    services: list,
    volumes: Object.keys(base.volumes ?? {}),
    networks: Object.keys(base.networks ?? {}),
    sources: [rel(baseFile), ...(exists(overrideFile) ? [rel(overrideFile)] : [])],
  };
}
