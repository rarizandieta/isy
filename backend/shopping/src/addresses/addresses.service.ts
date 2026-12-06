import { BadRequestException, ConflictException, Inject, Injectable, NotFoundException } from '@nestjs/common';
import { and, desc, eq, isNull, ne, sql } from 'drizzle-orm';
import type { Actor } from '../common/actor.js';
import { DRIZZLE } from '../database/database.constants.js';
import type { Database, DbOrTx } from '../database/database.module.js';
import { type BuyerAddress, buyerAddresses } from '../database/schema.js';
import type { CreateAddressDto, UpdateAddressDto } from './dto/address.dto.js';
import { type AddressView, toAddressView } from './views.js';

/** Tope de direcciones vivas por comprador (evita abuso; ajustable). */
export const MAX_ADDRESSES = 20;

const coord = (v: number | null | undefined) => (v === null || v === undefined ? null : v.toFixed(7));

/**
 * Direcciones de entrega del comprador. Todas pertenecen al USUARIO (x-user-id) y solo
 * él las ve o modifica: una dirección ajena responde 404 (no se revela que existe).
 */
@Injectable()
export class AddressesService {
  constructor(@Inject(DRIZZLE) private readonly db: Database) {}

  async list(actor: Actor): Promise<AddressView[]> {
    const rows = await this.db
      .select()
      .from(buyerAddresses)
      .where(and(eq(buyerAddresses.userId, actor.userId), isNull(buyerAddresses.deletedAt)))
      .orderBy(desc(buyerAddresses.isDefault), desc(buyerAddresses.updatedAt), desc(buyerAddresses.id));
    return rows.map(toAddressView);
  }

  async get(actor: Actor, id: number): Promise<AddressView> {
    return toAddressView(await this.findOwned(this.db, actor.userId, id));
  }

  async create(actor: Actor, dto: CreateAddressDto): Promise<AddressView> {
    this.assertCoordinates(dto.latitude, dto.longitude);
    const id = await this.db.transaction(async (tx) => {
      const [{ n }] = await tx
        .select({ n: sql<number>`count(*)`.mapWith(Number) })
        .from(buyerAddresses)
        .where(and(eq(buyerAddresses.userId, actor.userId), isNull(buyerAddresses.deletedAt)));
      if (n >= MAX_ADDRESSES) {
        throw new ConflictException(`Puedes guardar hasta ${MAX_ADDRESSES} direcciones. Elimina alguna para agregar otra.`);
      }
      // La primera dirección queda como predeterminada.
      const makeDefault = dto.isDefault === true || n === 0;
      if (makeDefault) await this.clearDefault(tx, actor.userId);
      const [row] = await tx
        .insert(buyerAddresses)
        .values({
          userId: actor.userId,
          label: dto.label,
          addressType: dto.addressType ?? 'home',
          contactName: dto.contactName,
          phone: dto.phone || null,
          country: dto.country || 'Guatemala',
          state: dto.state || null,
          city: dto.city || null,
          zone: dto.zone || null,
          addressLine1: dto.addressLine1,
          addressLine2: dto.addressLine2 || null,
          reference: dto.reference || null,
          latitude: coord(dto.latitude),
          longitude: coord(dto.longitude),
          isDefault: makeDefault,
          createdBy: actor.userId,
          updatedBy: actor.userId,
        })
        .returning({ id: buyerAddresses.id });
      return row.id;
    });
    return this.get(actor, id);
  }

  async update(actor: Actor, id: number, dto: UpdateAddressDto): Promise<AddressView> {
    const current = await this.findOwned(this.db, actor.userId, id);
    const lat = dto.latitude !== undefined ? dto.latitude : current.latitude === null ? null : Number(current.latitude);
    const lng = dto.longitude !== undefined ? dto.longitude : current.longitude === null ? null : Number(current.longitude);
    this.assertCoordinates(lat, lng);
    if (dto.isDefault === false && current.isDefault) {
      throw new BadRequestException('Para quitar la predeterminada, marca otra dirección como predeterminada.');
    }
    await this.db.transaction(async (tx) => {
      if (dto.isDefault === true && !current.isDefault) await this.clearDefault(tx, actor.userId);
      await tx
        .update(buyerAddresses)
        .set({
          ...(dto.label !== undefined && { label: dto.label }),
          ...(dto.addressType !== undefined && { addressType: dto.addressType }),
          ...(dto.contactName !== undefined && { contactName: dto.contactName }),
          ...(dto.phone !== undefined && { phone: dto.phone || null }),
          ...(dto.country !== undefined && { country: dto.country }),
          ...(dto.state !== undefined && { state: dto.state || null }),
          ...(dto.city !== undefined && { city: dto.city || null }),
          ...(dto.zone !== undefined && { zone: dto.zone || null }),
          ...(dto.addressLine1 !== undefined && { addressLine1: dto.addressLine1 }),
          ...(dto.addressLine2 !== undefined && { addressLine2: dto.addressLine2 || null }),
          ...(dto.reference !== undefined && { reference: dto.reference || null }),
          ...(dto.latitude !== undefined && { latitude: coord(dto.latitude) }),
          ...(dto.longitude !== undefined && { longitude: coord(dto.longitude) }),
          ...(dto.isDefault === true && { isDefault: true }),
          updatedAt: new Date(),
          updatedBy: actor.userId,
        })
        .where(eq(buyerAddresses.id, id));
    });
    return this.get(actor, id);
  }

  async setDefault(actor: Actor, id: number): Promise<AddressView> {
    const current = await this.findOwned(this.db, actor.userId, id);
    if (!current.isDefault) {
      await this.db.transaction(async (tx) => {
        await this.clearDefault(tx, actor.userId);
        await tx
          .update(buyerAddresses)
          .set({ isDefault: true, updatedAt: new Date(), updatedBy: actor.userId })
          .where(eq(buyerAddresses.id, id));
      });
    }
    return this.get(actor, id);
  }

  /** Borrado lógico. Si era la predeterminada, pasa a serlo la más reciente que quede. */
  async remove(actor: Actor, id: number): Promise<void> {
    const current = await this.findOwned(this.db, actor.userId, id);
    await this.db.transaction(async (tx) => {
      const now = new Date();
      await tx
        .update(buyerAddresses)
        .set({ deletedAt: now, isDefault: false, updatedAt: now, updatedBy: actor.userId })
        .where(eq(buyerAddresses.id, id));
      if (current.isDefault) {
        const [next] = await tx
          .select({ id: buyerAddresses.id })
          .from(buyerAddresses)
          .where(and(eq(buyerAddresses.userId, actor.userId), isNull(buyerAddresses.deletedAt), ne(buyerAddresses.id, id)))
          .orderBy(desc(buyerAddresses.updatedAt), desc(buyerAddresses.id))
          .limit(1);
        if (next) {
          await tx
            .update(buyerAddresses)
            .set({ isDefault: true, updatedAt: now, updatedBy: actor.userId })
            .where(eq(buyerAddresses.id, next.id));
        }
      }
    });
  }

  /** Dirección viva del usuario, o 404. Lo usa también el checkout. */
  async findOwned(db: DbOrTx, userId: number, id: number): Promise<BuyerAddress> {
    const [row] = await db
      .select()
      .from(buyerAddresses)
      .where(and(eq(buyerAddresses.id, id), eq(buyerAddresses.userId, userId), isNull(buyerAddresses.deletedAt)))
      .limit(1);
    if (!row) throw new NotFoundException('La dirección no existe.');
    return row;
  }

  private async clearDefault(db: DbOrTx, userId: number) {
    await db
      .update(buyerAddresses)
      .set({ isDefault: false })
      .where(and(eq(buyerAddresses.userId, userId), eq(buyerAddresses.isDefault, true), isNull(buyerAddresses.deletedAt)));
  }

  private assertCoordinates(lat: number | null | undefined, lng: number | null | undefined) {
    const hasLat = lat !== null && lat !== undefined;
    const hasLng = lng !== null && lng !== undefined;
    if (hasLat !== hasLng) throw new BadRequestException('Envía latitude y longitude juntas (o ninguna).');
  }
}
