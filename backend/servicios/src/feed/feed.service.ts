import { Inject, Injectable } from '@nestjs/common';
import { and, count, desc, eq, isNull, sql } from 'drizzle-orm';
import { DRIZZLE } from '../database/database.constants.js';
import type { Database } from '../database/database.module.js';
import type { PricingModel, ServiceFlow } from '../database/schema.js';
import { serviceOfferings, servicePages } from '../database/schema.js';
import { CoverageCatalog } from '../catalog/coverage.service.js';
import { imageUrl } from '../catalog/views.js';
import { toNumber } from '../domain/pricing.js';

/**
 * Referencia ligera de la página dueña del servicio, para pintar el encabezado y la
 * imagen de la tarjeta (equivale a `store` en el feed de ministores).
 */
export interface FeedPageRef {
  id: number;
  name: string;
  category: string;
  accentColor: string;
  zone: string | null;
  /** URL relativa pública (`/service-images/:id`) o null. */
  logoUrl: string | null;
  coverUrl: string | null;
}

export interface FeedItem {
  offeringId: number;
  pageId: number;
  pageName: string;
  providerProfileId: number;
  category: string;
  accentColor: string;
  name: string;
  /** Resumen recortado (el detalle completo está en GET /service-pages/:id). */
  description: string | null;
  flow: ServiceFlow;
  pricing: PricingModel;
  price: number | null;
  unit: string;
  durationMinutes: number | null;
  isFeatured: boolean;
  publishedAt: string | null;
  page: FeedPageRef;
}

/** Misma forma que el feed de ministores: `total` permite saber si hay más páginas. */
export interface FeedPage {
  items: FeedItem[];
  total: number;
  limit: number;
  offset: number;
}

const DESCRIPTION_MAX = 280;

@Injectable()
export class FeedService {
  constructor(
    @Inject(DRIZZLE) private readonly db: Database,
    private readonly coverage: CoverageCatalog,
  ) {}

  /**
   * Servicios publicados de páginas disponibles, del más reciente al más antiguo.
   * Expone solo datos públicos: nada de solicitudes, clientes ni identidades de usuario.
   */
  async list(limit: number, offset: number): Promise<FeedPage> {
    const visible = and(
      eq(serviceOfferings.status, 'published'),
      isNull(serviceOfferings.deletedAt),
      isNull(servicePages.deletedAt),
      eq(servicePages.isAvailable, true),
    );

    const [rows, [{ total }]] = await Promise.all([
      this.db
        .select({ o: serviceOfferings, p: servicePages })
        .from(serviceOfferings)
        .innerJoin(servicePages, eq(servicePages.id, serviceOfferings.pageId))
        .where(visible)
        .orderBy(sql`${serviceOfferings.publishedAt} desc nulls last`, desc(serviceOfferings.id))
        .limit(limit)
        .offset(offset),
      this.db
        .select({ total: count() })
        .from(serviceOfferings)
        .innerJoin(servicePages, eq(servicePages.id, serviceOfferings.pageId))
        .where(visible),
    ]);

    // Zona de cada página: su cobertura (solo si atiende a domicilio) o, si no, el texto heredado.
    const zoneByPage = new Map<number, string | null>();
    for (const { p } of rows) {
      if (zoneByPage.has(p.id)) continue;
      const view = p.modes.includes('at_client')
        ? await this.coverage.describe(p.coverageZoneIds, p.coverageSectorIds)
        : null;
      zoneByPage.set(p.id, (view && this.coverage.label(view)) ?? p.zone);
    }

    return {
      items: rows.map(({ o, p }) => ({
        offeringId: o.id,
        pageId: p.id,
        pageName: p.name,
        providerProfileId: p.providerProfileId,
        category: p.category,
        accentColor: p.accentColor,
        name: o.name,
        description:
          o.description && o.description.length > DESCRIPTION_MAX ? `${o.description.slice(0, DESCRIPTION_MAX - 1)}…` : o.description,
        flow: o.flow,
        pricing: o.pricing,
        price: toNumber(o.price),
        unit: o.unit,
        durationMinutes: o.durationMinutes,
        isFeatured: o.isFeatured,
        publishedAt: o.publishedAt?.toISOString() ?? null,
        page: {
          id: p.id,
          name: p.name,
          category: p.category,
          accentColor: p.accentColor,
          zone: zoneByPage.get(p.id) ?? null,
          logoUrl: imageUrl(p.logoImageId),
          coverUrl: imageUrl(p.coverImageId),
        },
      })),
      total: Number(total),
      limit,
      offset,
    };
  }
}
