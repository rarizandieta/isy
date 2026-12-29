import { BadRequestException, Injectable, Logger, ServiceUnavailableException } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';

/** Sector del catálogo de cobertura (fuente: ministores). */
interface CatalogSector {
  id: number;
  zoneId: number;
  name: string;
}

/** Condado del catálogo de cobertura (fuente: ministores). */
interface CatalogZone {
  id: number;
  name: string;
  sectors: CatalogSector[];
}

/** Cobertura de una página tal como la ve la app: ids resueltos a nombres. */
export interface CoverageView {
  /** Condados cubiertos COMPLETOS. */
  coverageZones: Array<{ id: number; name: string }>;
  /** Sectores cubiertos individualmente. */
  coverageSectors: Array<{ id: number; zoneId: number; zoneName: string; name: string }>;
}

export const NO_COVERAGE: CoverageView = { coverageZones: [], coverageSectors: [] };

const TTL_MS = 5 * 60 * 1000;
const TIMEOUT_MS = 5000;

const isRecord = (v: unknown): v is Record<string, unknown> => typeof v === 'object' && v !== null && !Array.isArray(v);
const str = (v: unknown): string => (typeof v === 'string' ? v : '');
const toInt = (v: unknown): number | null => {
  const n = typeof v === 'number' ? v : typeof v === 'string' ? Number(v) : NaN;
  return Number.isInteger(n) ? n : null;
};

/**
 * Catálogo de condados y sectores de cobertura. El dueño es ministores
 * (`GET /catalogs/coverage-zones`); servicios solo guarda los ids que elige cada página y
 * los valida/resuelve contra ese catálogo por la RED INTERNA (con caché de unos minutos).
 *
 * - Al ESCRIBIR, si ministores no responde se devuelve 503 (no se guardan ids sin validar).
 * - Al LEER, si no responde la página igual se muestra, solo sin los nombres de cobertura.
 */
@Injectable()
export class CoverageCatalog {
  private readonly logger = new Logger('CoverageCatalog');
  private readonly baseUrl: string;
  private cache: { at: number; zones: CatalogZone[] } | null = null;

  constructor(config: ConfigService) {
    this.baseUrl = config.get<string>('MINISTORES_URL') ?? 'http://ministores:3002';
  }

  /**
   * Valida los ids contra el catálogo (400 si alguno no existe) y devuelve la cobertura
   * normalizada: sin repetidos y sin sectores sueltos de un condado ya cubierto completo.
   */
  async normalize(zoneIds: number[], sectorIds: number[]): Promise<{ zoneIds: number[]; sectorIds: number[] }> {
    const zones = [...new Set(zoneIds)];
    const sectors = [...new Set(sectorIds)];
    if (zones.length === 0 && sectors.length === 0) return { zoneIds: [], sectorIds: [] };

    let catalog = await this.load(false);
    if (!this.allKnown(catalog, zones, sectors)) catalog = await this.load(true); // pudo agregarse algo nuevo
    if (!this.allKnown(catalog, zones, sectors)) {
      throw new BadRequestException('Alguna zona o sector de cobertura no existe en el catálogo.');
    }
    const full = new Set(zones);
    const bySector = new Map(catalog.flatMap((z) => z.sectors.map((s) => [s.id, s] as const)));
    return { zoneIds: zones, sectorIds: sectors.filter((id) => !full.has(bySector.get(id)!.zoneId)) };
  }

  /** Ids -> nombres. Sin conexión con ministores devuelve vacío (la página no debe fallar por esto). */
  async describe(zoneIds: number[], sectorIds: number[]): Promise<CoverageView> {
    if (zoneIds.length === 0 && sectorIds.length === 0) return NO_COVERAGE;
    let catalog: CatalogZone[];
    try {
      catalog = await this.load(false);
    } catch {
      return NO_COVERAGE;
    }
    const zoneById = new Map(catalog.map((z) => [z.id, z]));
    const sectorById = new Map(catalog.flatMap((z) => z.sectors.map((s) => [s.id, s] as const)));
    return {
      coverageZones: zoneIds.flatMap((id) => {
        const z = zoneById.get(id);
        return z ? [{ id, name: z.name }] : [];
      }),
      coverageSectors: sectorIds.flatMap((id) => {
        const s = sectorById.get(id);
        return s ? [{ id, zoneId: s.zoneId, zoneName: zoneById.get(s.zoneId)?.name ?? '', name: s.name }] : [];
      }),
    };
  }

  /** Texto corto para el feed: "Condado Florenza, Pasaje Navarra". Null si no hay cobertura. */
  label(view: CoverageView): string | null {
    const parts = [...view.coverageZones.map((z) => z.name), ...view.coverageSectors.map((s) => s.name)];
    return parts.length > 0 ? parts.join(', ') : null;
  }

  private allKnown(catalog: CatalogZone[], zoneIds: number[], sectorIds: number[]): boolean {
    const zones = new Set(catalog.map((z) => z.id));
    const sectors = new Set(catalog.flatMap((z) => z.sectors.map((s) => s.id)));
    return zoneIds.every((id) => zones.has(id)) && sectorIds.every((id) => sectors.has(id));
  }

  private async load(force: boolean): Promise<CatalogZone[]> {
    if (!force && this.cache && Date.now() - this.cache.at < TTL_MS) return this.cache.zones;
    let res: Response;
    try {
      res = await fetch(`${this.baseUrl}/catalogs/coverage-zones`, {
        headers: { accept: 'application/json' },
        signal: AbortSignal.timeout(TIMEOUT_MS),
      });
    } catch (err) {
      this.logger.error(`ministores no responde: ${err instanceof Error ? err.message : String(err)}`);
      throw this.unavailable();
    }
    if (!res.ok) {
      this.logger.error(`ministores respondió ${res.status} al leer el catálogo de cobertura`);
      throw this.unavailable();
    }
    let body: unknown;
    try {
      body = await res.json();
    } catch {
      throw this.unavailable();
    }
    const zones = (Array.isArray(body) ? body : []).flatMap((raw): CatalogZone[] => {
      if (!isRecord(raw)) return [];
      const id = toInt(raw.id);
      if (id === null) return [];
      const sectors = (Array.isArray(raw.sectors) ? raw.sectors : []).flatMap((s): CatalogSector[] => {
        if (!isRecord(s)) return [];
        const sid = toInt(s.id);
        return sid === null ? [] : [{ id: sid, zoneId: id, name: str(s.name) }];
      });
      return [{ id, name: str(raw.name), sectors }];
    });
    this.cache = { at: Date.now(), zones };
    return zones;
  }

  private unavailable() {
    return new ServiceUnavailableException(
      'No se pudo verificar la zona de cobertura en este momento. Inténtalo de nuevo.',
    );
  }
}
