import { Inject, Injectable } from '@nestjs/common';
import { and, desc, eq, isNull, sql } from 'drizzle-orm';
import { DRIZZLE } from '../database/database.constants.js';
import type { Database } from '../database/database.module.js';
import type { PricingModel, ServiceFlow } from '../database/schema.js';
import { serviceOfferings, servicePages } from '../database/schema.js';
import { toNumber } from '../domain/pricing.js';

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
  publishedAt: string | null;
}

export interface FeedPage {
  items: FeedItem[];
  limit: number;
  offset: number;
}

const DESCRIPTION_MAX = 280;

@Injectable()
export class FeedService {
  constructor(@Inject(DRIZZLE) private readonly db: Database) {}

  /**
   * Servicios publicados de páginas disponibles, del más reciente al más antiguo.
   * Expone solo datos públicos: nada de solicitudes, clientes ni identidades de usuario.
   */
  async list(limit: number, offset: number): Promise<FeedPage> {
    const rows = await this.db
      .select({ o: serviceOfferings, p: servicePages })
      .from(serviceOfferings)
      .innerJoin(servicePages, eq(servicePages.id, serviceOfferings.pageId))
      .where(
        and(
          eq(serviceOfferings.status, 'published'),
          isNull(serviceOfferings.deletedAt),
          isNull(servicePages.deletedAt),
          eq(servicePages.isAvailable, true),
        ),
      )
      .orderBy(sql`${serviceOfferings.publishedAt} desc nulls last`, desc(serviceOfferings.id))
      .limit(limit)
      .offset(offset);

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
        publishedAt: o.publishedAt?.toISOString() ?? null,
      })),
      limit,
      offset,
    };
  }
}
