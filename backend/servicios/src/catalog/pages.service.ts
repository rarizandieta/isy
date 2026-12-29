import { BadRequestException, ConflictException, Inject, Injectable, NotFoundException } from '@nestjs/common';
import { and, asc, eq, inArray, isNull, notInArray, sql } from 'drizzle-orm';
import type { Actor } from '../common/actor.js';
import { DRIZZLE } from '../database/database.constants.js';
import type { Database } from '../database/database.module.js';
import { serviceOfferings, servicePageImages, servicePages, serviceRequests } from '../database/schema.js';
import { type DecodedImage, type PageImageKind, decodePageImage } from '../domain/images.js';
import { CLOSED_STATUSES } from '../domain/request-state.js';
import { CoverageCatalog } from './coverage.service.js';
import type { CreatePageDto, UpdatePageDto } from './dto/page.dto.js';
import { OfferingsService } from './offerings.service.js';
import { PageAccess } from './page-access.service.js';
import { findTemplate } from './service-templates.js';
import { type PageStats, type PageView, toPageView } from './views.js';
import type { ServicePage } from '../database/schema.js';

const DEFAULT_ACCENT = '#EF6C00';

const PAGE_TAKEN = 'Este perfil ya tiene una página de servicios. Para otro negocio, crea un perfil nuevo.';

type Tx = Parameters<Parameters<Database['transaction']>[0]>[0];

@Injectable()
export class PagesService {
  constructor(
    @Inject(DRIZZLE) private readonly db: Database,
    private readonly offerings: OfferingsService,
    private readonly access: PageAccess,
    private readonly coverage: CoverageCatalog,
  ) {}

  /**
   * Crea la página del perfil activo (UNA por perfil: 409 si ya tiene). Con `templateId` se precargan categoría, modalidades,
   * color y los servicios de ejemplo (como BORRADOR) con su formulario, todo en una
   * transacción: o queda completa o no queda nada.
   */
  async create(actor: Actor, dto: CreatePageDto): Promise<PageView> {
    const template = dto.templateId ? findTemplate(dto.templateId) : undefined;
    if (dto.templateId && !template) {
      throw new BadRequestException(`La plantilla "${dto.templateId}" no existe.`);
    }

    // Una página por perfil (como una tienda por perfil vendedor). El índice único parcial
    // lo garantiza también bajo carrera (ver el catch).
    const [existing] = await this.db
      .select({ id: servicePages.id })
      .from(servicePages)
      .where(and(eq(servicePages.providerProfileId, actor.profileId), isNull(servicePages.deletedAt)))
      .limit(1);
    if (existing) throw new ConflictException(PAGE_TAKEN);

    // Imágenes: se validan ANTES de abrir la transacción (400/415 si no son válidas).
    const logo = decodePageImage(dto.logoImageBase64);
    const cover = decodePageImage(dto.coverImageBase64);

    // Cobertura de entrega: solo con la modalidad a domicilio; se valida contra el catálogo.
    const modes = dto.modes ?? template?.modes ?? ['in_person'];
    const cov = modes.includes('at_client')
      ? await this.coverage.normalize(dto.coverageZoneIds ?? [], dto.coverageSectorIds ?? [])
      : { zoneIds: [], sectorIds: [] };

    const pageId = await this.db.transaction(async (tx) => {
      const [page] = await tx
        .insert(servicePages)
        .values({
          providerProfileId: actor.profileId,
          providerUserId: actor.userId,
          name: dto.name,
          tagline: dto.tagline || null,
          description: dto.description || null,
          category: dto.category ?? template?.category ?? 'Otro',
          accentColor: (dto.accentColor ?? template?.accentColor ?? DEFAULT_ACCENT).toUpperCase(),
          isAvailable: dto.isAvailable ?? true,
          schedule: dto.schedule || null,
          zone: dto.zone || null,
          coverageZoneIds: cov.zoneIds,
          coverageSectorIds: cov.sectorIds,
          modes,
          paymentMethods: dto.paymentMethods ?? template?.paymentMethods ?? ['cash'],
          createdBy: actor.userId,
          updatedBy: actor.userId,
        })
        .returning({ id: servicePages.id });

      const logoImageId = logo ? await this.insertImage(tx, page.id, 'logo', logo, actor.userId) : null;
      const coverImageId = cover ? await this.insertImage(tx, page.id, 'cover', cover, actor.userId) : null;
      if (logoImageId !== null || coverImageId !== null) {
        await tx.update(servicePages).set({ logoImageId, coverImageId }).where(eq(servicePages.id, page.id));
      }

      for (const [i, o] of (template?.offerings ?? []).entries()) {
        await this.offerings.insertWithin(tx, page.id, { ...o, status: 'draft' }, actor.userId, i);
      }
      return page.id;
    }).catch((err: unknown) => {
      if ((err as { code?: string })?.code === '23505') throw new ConflictException(PAGE_TAKEN);
      throw err;
    });
    return this.get(actor, pageId);
  }

  /** Detalle de una página. Los visitantes ven solo los servicios publicados; el dueño, todos. */
  async get(actor: Actor, pageId: number): Promise<PageView> {
    const page = await this.access.findActive(pageId);
    const view = await this.withCoverage(page, toPageView(page, actor));
    view.offerings = await this.offerings.listByPage(page.id, view.isOwner);
    if (view.isOwner) view.stats = (await this.statsFor([page.id])).get(page.id);
    return view;
  }

  /** Página del perfil activo (0 o 1; se devuelve como lista), con contadores para el badge. */
  async listMine(actor: Actor): Promise<PageView[]> {
    const rows = await this.db
      .select()
      .from(servicePages)
      .where(and(eq(servicePages.providerProfileId, actor.profileId), isNull(servicePages.deletedAt)))
      .orderBy(asc(servicePages.id));
    const stats = await this.statsFor(rows.map((r) => r.id));
    return Promise.all(rows.map(async (r) => ({ ...(await this.withCoverage(r, toPageView(r, actor))), stats: stats.get(r.id) })));
  }

  /** Páginas de un perfil de servicios (para el botón "Ver servicios" del perfil de una tienda). */
  async listByProvider(actor: Actor, providerProfileId: number): Promise<PageView[]> {
    const rows = await this.db
      .select()
      .from(servicePages)
      .where(and(eq(servicePages.providerProfileId, providerProfileId), isNull(servicePages.deletedAt)))
      .orderBy(asc(servicePages.id));
    const stats = await this.statsFor(rows.map((r) => r.id));
    return Promise.all(rows.map(async (r) => {
      const view = await this.withCoverage(r, toPageView(r, actor));
      const s = stats.get(r.id);
      // Los visitantes solo reciben cuántos servicios publicados hay; el resto es del dueño.
      view.stats = view.isOwner
        ? s
        : { offeringCount: s?.publishedCount ?? 0, publishedCount: s?.publishedCount ?? 0, newRequestCount: 0 };
      return view;
    }));
  }

  async update(actor: Actor, pageId: number, dto: UpdatePageDto): Promise<PageView> {
    const page = await this.access.assertOwner(actor, pageId);

    // Imágenes: undefined = sin cambios; null/'' = quitar; texto = reemplazar (se valida antes).
    const logo = dto.logoImageBase64 === undefined ? undefined : decodePageImage(dto.logoImageBase64);
    const cover = dto.coverImageBase64 === undefined ? undefined : decodePageImage(dto.coverImageBase64);

    // Cobertura: sin la modalidad a domicilio no aplica y se limpia; si no, solo cambia cuando
    // llega alguna de las dos listas (la otra se conserva) y se valida contra el catálogo.
    const finalModes = dto.modes ?? page.modes;
    let coveragePatch: { coverageZoneIds: number[]; coverageSectorIds: number[] } | undefined;
    if (!finalModes.includes('at_client')) {
      coveragePatch = { coverageZoneIds: [], coverageSectorIds: [] };
    } else if (dto.coverageZoneIds !== undefined || dto.coverageSectorIds !== undefined) {
      const n = await this.coverage.normalize(
        dto.coverageZoneIds ?? page.coverageZoneIds,
        dto.coverageSectorIds ?? page.coverageSectorIds,
      );
      coveragePatch = { coverageZoneIds: n.zoneIds, coverageSectorIds: n.sectorIds };
    }

    await this.db.transaction(async (tx) => {
      const imagePatch: { logoImageId?: number | null; coverImageId?: number | null } = {};
      const obsolete: number[] = [];
      if (logo !== undefined) {
        imagePatch.logoImageId = logo ? await this.insertImage(tx, pageId, 'logo', logo, actor.userId) : null;
        if (page.logoImageId !== null) obsolete.push(page.logoImageId);
      }
      if (cover !== undefined) {
        imagePatch.coverImageId = cover ? await this.insertImage(tx, pageId, 'cover', cover, actor.userId) : null;
        if (page.coverImageId !== null) obsolete.push(page.coverImageId);
      }

      await tx
        .update(servicePages)
        .set({
          ...(dto.name !== undefined && { name: dto.name }),
          ...(dto.tagline !== undefined && { tagline: dto.tagline || null }),
          ...(dto.description !== undefined && { description: dto.description || null }),
          ...(dto.category !== undefined && { category: dto.category }),
          ...(dto.accentColor !== undefined && { accentColor: dto.accentColor.toUpperCase() }),
          ...(dto.isAvailable !== undefined && { isAvailable: dto.isAvailable }),
          ...(dto.schedule !== undefined && { schedule: dto.schedule || null }),
          ...(dto.zone !== undefined && { zone: dto.zone || null }),
          ...coveragePatch,
          ...(dto.modes !== undefined && { modes: dto.modes }),
          ...(dto.paymentMethods !== undefined && { paymentMethods: dto.paymentMethods }),
          ...imagePatch,
          updatedAt: new Date(),
          updatedBy: actor.userId,
        })
        .where(eq(servicePages.id, pageId));

      // La imagen reemplazada o quitada se borra: no quedan huérfanas.
      if (obsolete.length > 0) {
        await tx.delete(servicePageImages).where(inArray(servicePageImages.id, obsolete));
      }
    });
    return this.get(actor, pageId);
  }

  /**
   * Imagen pública de una página (logo o portada) para GET /service-images/:id. 404 si no
   * existe o si su página fue eliminada.
   */
  async getImage(imageId: number): Promise<{ mimeType: string; sizeBytes: number; sha256: string; data: Buffer }> {
    const [row] = await this.db
      .select({
        mimeType: servicePageImages.mimeType,
        sizeBytes: servicePageImages.sizeBytes,
        sha256: servicePageImages.sha256,
        data: servicePageImages.data,
      })
      .from(servicePageImages)
      .innerJoin(servicePages, eq(servicePages.id, servicePageImages.pageId))
      .where(and(eq(servicePageImages.id, imageId), isNull(servicePages.deletedAt)))
      .limit(1);
    if (!row) throw new NotFoundException('La imagen no existe.');
    return row;
  }

  private async insertImage(
    tx: Tx,
    pageId: number,
    kind: PageImageKind,
    image: DecodedImage,
    userId: number,
  ): Promise<number> {
    const [row] = await tx
      .insert(servicePageImages)
      .values({
        pageId,
        kind,
        mimeType: image.mimeType,
        sizeBytes: image.sizeBytes,
        sha256: image.sha256,
        data: image.data,
        createdBy: userId,
        updatedBy: userId,
      })
      .returning({ id: servicePageImages.id });
    return row.id;
  }
  /**
   * Borrado lógico de la página y sus servicios. Se rechaza mientras haya solicitudes activas
   * (nuevas, cotizadas, en proceso…): primero hay que resolverlas. El historial queda intacto.
   */
  async remove(actor: Actor, pageId: number): Promise<void> {
    await this.access.assertOwner(actor, pageId);
    const [{ open }] = await this.db
      .select({ open: sql<number>`count(*)`.mapWith(Number) })
      .from(serviceRequests)
      .where(and(eq(serviceRequests.pageId, pageId), notInArray(serviceRequests.status, CLOSED_STATUSES)));
    if (open > 0) {
      throw new ConflictException(
        `La página tiene ${open} solicitud(es) activa(s). Resuélvelas o ciérralas antes de eliminarla.`,
      );
    }
    const now = new Date();
    await this.db.transaction(async (tx) => {
      await tx
        .update(serviceOfferings)
        .set({ deletedAt: now, updatedAt: now, updatedBy: actor.userId })
        .where(and(eq(serviceOfferings.pageId, pageId), isNull(serviceOfferings.deletedAt)));
      await tx
        .update(servicePages)
        .set({ deletedAt: now, updatedAt: now, updatedBy: actor.userId })
        .where(eq(servicePages.id, pageId));
      // Sin página no hay quien muestre sus imágenes: se liberan.
      await tx.delete(servicePageImages).where(eq(servicePageImages.pageId, pageId));
    });
  }

  /** Añade a la vista los nombres de la cobertura (resueltos contra el catálogo de ministores). */
  private async withCoverage(page: ServicePage, view: PageView): Promise<PageView> {
    const names = await this.coverage.describe(page.coverageZoneIds, page.coverageSectorIds);
    return { ...view, ...names };
  }

  /** Contadores por página en dos consultas agrupadas (no una por página). */
  private async statsFor(pageIds: number[]): Promise<Map<number, PageStats>> {
    const out = new Map<number, PageStats>();
    if (pageIds.length === 0) return out;

    const offerings = await this.db
      .select({
        pageId: serviceOfferings.pageId,
        total: sql<number>`count(*)`.mapWith(Number),
        published: sql<number>`count(*) filter (where ${serviceOfferings.status} = 'published')`.mapWith(Number),
      })
      .from(serviceOfferings)
      .where(and(inArray(serviceOfferings.pageId, pageIds), isNull(serviceOfferings.deletedAt)))
      .groupBy(serviceOfferings.pageId);

    const pending = await this.db
      .select({ pageId: serviceRequests.pageId, n: sql<number>`count(*)`.mapWith(Number) })
      .from(serviceRequests)
      .where(and(inArray(serviceRequests.pageId, pageIds), eq(serviceRequests.status, 'pending')))
      .groupBy(serviceRequests.pageId);

    for (const id of pageIds) {
      const o = offerings.find((x) => x.pageId === id);
      out.set(id, {
        offeringCount: o?.total ?? 0,
        publishedCount: o?.published ?? 0,
        newRequestCount: pending.find((x) => x.pageId === id)?.n ?? 0,
      });
    }
    return out;
  }
}
