import { BadRequestException, Inject, Injectable, NotFoundException } from '@nestjs/common';
import { and, asc, desc, eq, inArray, isNull, notInArray, sql } from 'drizzle-orm';
import type { Actor } from '../common/actor.js';
import { DRIZZLE } from '../database/database.constants.js';
import type { Database, DbOrTx, Tx } from '../database/database.module.js';
import {
  type FieldType,
  type OfferingStatus,
  type PricingModel,
  type ServiceFlow,
  type ServiceOffering,
  serviceOfferings,
  serviceRequestFields,
} from '../database/schema.js';
import { type FieldDefInput, normalizeOptions, validateFieldDefs } from '../domain/form.js';
import { pricingNeedsPrice, toNumber } from '../domain/pricing.js';
import type { CreateOfferingDto, UpdateOfferingDto } from './dto/offering.dto.js';
import { PageAccess } from './page-access.service.js';
import { type OfferingView, toOfferingView } from './views.js';

/** Valores finales de un servicio, ya combinados y validados. */
interface OfferingValues {
  name: string;
  description: string | null;
  flow: ServiceFlow;
  pricing: PricingModel;
  price: number | null;
  unit: string;
  durationMinutes: number | null;
  isFeatured: boolean;
  status: OfferingStatus;
}

/** Entrada para crear un servicio (desde el DTO o desde una plantilla). */
export interface NewOfferingInput {
  name: string;
  description?: string | null;
  flow?: ServiceFlow;
  pricing?: PricingModel;
  price?: number | null;
  unit?: string;
  durationMinutes?: number | null;
  isFeatured?: boolean;
  status?: OfferingStatus;
  fields?: FieldDefInput[];
}

@Injectable()
export class OfferingsService {
  constructor(
    @Inject(DRIZZLE) private readonly db: Database,
    private readonly access: PageAccess,
  ) {}

  /* ----------------------------- lecturas ----------------------------- */

  /** Servicios de una página con su formulario. Los visitantes solo ven los publicados. */
  async listByPage(pageId: number, includeDrafts: boolean, db: DbOrTx = this.db): Promise<OfferingView[]> {
    const where = and(
      eq(serviceOfferings.pageId, pageId),
      isNull(serviceOfferings.deletedAt),
      includeDrafts ? undefined : eq(serviceOfferings.status, 'published'),
    );
    const rows = await db
      .select()
      .from(serviceOfferings)
      .where(where)
      .orderBy(desc(serviceOfferings.isFeatured), asc(serviceOfferings.position), asc(serviceOfferings.id));
    return this.attachFields(rows, db);
  }

  async get(actor: Actor, pageId: number, offeringId: number): Promise<OfferingView> {
    const page = await this.access.findActive(pageId);
    const isOwner = page.providerProfileId === actor.profileId;
    const row = await this.findRow(pageId, offeringId);
    // Un borrador no existe para quien no es dueño.
    if (!row || (row.status !== 'published' && !isOwner)) throw new NotFoundException('El servicio no existe.');
    return (await this.attachFields([row], this.db))[0];
  }

  /* ----------------------------- escritura ---------------------------- */

  async create(actor: Actor, pageId: number, dto: CreateOfferingDto): Promise<OfferingView> {
    await this.access.assertOwner(actor, pageId);
    const input: NewOfferingInput = {
      name: dto.name,
      description: dto.description,
      flow: dto.flow,
      pricing: dto.pricing,
      price: dto.price,
      unit: dto.unit,
      durationMinutes: dto.durationMinutes,
      isFeatured: dto.isFeatured,
      status: dto.status,
      fields: dto.fields,
    };
    const id = await this.db.transaction(async (tx) => {
      const [{ next }] = await tx
        .select({ next: sql<number>`coalesce(max(${serviceOfferings.position}), -1) + 1`.mapWith(Number) })
        .from(serviceOfferings)
        .where(eq(serviceOfferings.pageId, pageId));
      return this.insertWithin(tx, pageId, input, actor.userId, next);
    });
    return this.get(actor, pageId, id);
  }

  async update(actor: Actor, pageId: number, offeringId: number, dto: UpdateOfferingDto): Promise<OfferingView> {
    await this.access.assertOwner(actor, pageId);
    const current = await this.findRow(pageId, offeringId);
    if (!current) throw new NotFoundException('El servicio no existe.');

    const values = this.resolveValues(dto, current);
    if (dto.fields) validateFieldDefs(dto.fields);

    await this.db.transaction(async (tx) => {
      await tx
        .update(serviceOfferings)
        .set({
          ...values,
          price: values.price === null ? null : values.price.toFixed(2),
          // Se fija la primera vez que se publica y se conserva si luego vuelve a borrador.
          publishedAt: values.status === 'published' && !current.publishedAt ? new Date() : current.publishedAt,
          updatedAt: new Date(),
          updatedBy: actor.userId,
        })
        .where(eq(serviceOfferings.id, offeringId));
      if (dto.fields) await this.syncFields(tx, offeringId, dto.fields, actor.userId);
    });
    return this.get(actor, pageId, offeringId);
  }

  /**
   * Borrado lógico. Las solicitudes ya recibidas se conservan (guardan snapshot del nombre,
   * unidad y flujo), así que el historial sigue siendo legible.
   */
  async remove(actor: Actor, pageId: number, offeringId: number): Promise<void> {
    await this.access.assertOwner(actor, pageId);
    const current = await this.findRow(pageId, offeringId);
    if (!current) throw new NotFoundException('El servicio no existe.');
    await this.db
      .update(serviceOfferings)
      .set({ deletedAt: new Date(), updatedAt: new Date(), updatedBy: actor.userId })
      .where(eq(serviceOfferings.id, offeringId));
  }

  /**
   * Inserta un servicio con su formulario dentro de una transacción. Lo usa también la
   * creación de páginas desde plantilla.
   */
  async insertWithin(tx: Tx, pageId: number, input: NewOfferingInput, userId: number, position: number): Promise<number> {
    const values = this.resolveValues(input);
    if (input.fields) validateFieldDefs(input.fields);
    const [row] = await tx
      .insert(serviceOfferings)
      .values({
        pageId,
        ...values,
        price: values.price === null ? null : values.price.toFixed(2),
        publishedAt: values.status === 'published' ? new Date() : null,
        position,
        createdBy: userId,
        updatedBy: userId,
      })
      .returning({ id: serviceOfferings.id });
    if (input.fields?.length) await this.syncFields(tx, row.id, input.fields, userId);
    return row.id;
  }

  /* ------------------------------ helpers ----------------------------- */

  private async findRow(pageId: number, offeringId: number): Promise<ServiceOffering | undefined> {
    const [row] = await this.db
      .select()
      .from(serviceOfferings)
      .where(
        and(eq(serviceOfferings.id, offeringId), eq(serviceOfferings.pageId, pageId), isNull(serviceOfferings.deletedAt)),
      )
      .limit(1);
    return row;
  }

  private async attachFields(rows: ServiceOffering[], db: DbOrTx): Promise<OfferingView[]> {
    if (rows.length === 0) return [];
    const fields = await db
      .select()
      .from(serviceRequestFields)
      .where(
        inArray(
          serviceRequestFields.offeringId,
          rows.map((r) => r.id),
        ),
      )
      .orderBy(asc(serviceRequestFields.position), asc(serviceRequestFields.id));
    return rows.map((r) =>
      toOfferingView(
        r,
        fields.filter((f) => f.offeringId === r.id),
      ),
    );
  }

  /**
   * Combina lo enviado con lo existente y valida la coherencia del precio:
   *  - fixed / from / per_unit  → precio > 0 obligatorio;
   *  - quote / free             → sin precio (si venía uno, se descarta).
   */
  private resolveValues(dto: UpdateOfferingDto | NewOfferingInput, base?: ServiceOffering): OfferingValues {
    const pricing = dto.pricing ?? base?.pricing ?? 'quote';
    let price: number | null = null;
    if (pricingNeedsPrice(pricing)) {
      const candidate = dto.price !== undefined && dto.price !== null ? dto.price : toNumber(base?.price);
      if (candidate === null || candidate === undefined || !(candidate > 0)) {
        throw new BadRequestException(`El modelo de precio "${pricing}" requiere un precio mayor que 0.`);
      }
      price = candidate;
    }

    const name = (dto.name ?? base?.name ?? '').trim();
    if (!name) throw new BadRequestException('El nombre del servicio es obligatorio.');

    return {
      name,
      description:
        dto.description !== undefined ? ((dto.description as string | null)?.trim() || null) : (base?.description ?? null),
      flow: dto.flow ?? base?.flow ?? 'quote',
      pricing,
      price,
      unit: (dto.unit ?? base?.unit ?? 'servicio').trim(),
      durationMinutes: dto.durationMinutes !== undefined ? (dto.durationMinutes ?? null) : (base?.durationMinutes ?? null),
      isFeatured: dto.isFeatured ?? base?.isFeatured ?? false,
      status: dto.status ?? base?.status ?? 'draft',
    };
  }

  /**
   * Reemplaza el formulario por la lista recibida, conservando el id de los campos que ya
   * existían (así las apps no pierden referencias) y borrando los que ya no vengan.
   */
  private async syncFields(tx: Tx, offeringId: number, fields: FieldDefInput[], userId: number): Promise<void> {
    const existing = await tx
      .select({ id: serviceRequestFields.id })
      .from(serviceRequestFields)
      .where(eq(serviceRequestFields.offeringId, offeringId));
    const existingIds = new Set(existing.map((e) => e.id));

    // La cantidad puede cambiar de campo en un mismo guardado: el índice único parcial
    // (un solo isQuantity por servicio) exige liberarla primero.
    await tx.update(serviceRequestFields).set({ isQuantity: false }).where(eq(serviceRequestFields.offeringId, offeringId));

    const keep: number[] = [];
    for (const [position, f] of fields.entries()) {
      const values = {
        label: f.label.trim(),
        type: f.type as FieldType,
        isRequired: !!f.isRequired,
        hint: f.hint?.trim() || null,
        options: normalizeOptions(f),
        isQuantity: !!f.isQuantity,
        position,
        updatedAt: new Date(),
        updatedBy: userId,
      };
      if (f.id !== undefined) {
        if (!existingIds.has(f.id)) throw new BadRequestException(`El campo ${f.id} no pertenece a este servicio.`);
        await tx.update(serviceRequestFields).set(values).where(eq(serviceRequestFields.id, f.id));
        keep.push(f.id);
      } else {
        const [row] = await tx
          .insert(serviceRequestFields)
          .values({ offeringId, ...values, createdBy: userId })
          .returning({ id: serviceRequestFields.id });
        keep.push(row.id);
      }
    }

    await tx
      .delete(serviceRequestFields)
      .where(
        and(
          eq(serviceRequestFields.offeringId, offeringId),
          keep.length ? notInArray(serviceRequestFields.id, keep) : undefined,
        ),
      );
  }
}
