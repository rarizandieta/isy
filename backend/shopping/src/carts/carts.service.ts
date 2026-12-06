import {
  BadRequestException,
  ConflictException,
  Inject,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { and, asc, desc, eq, inArray, sql } from 'drizzle-orm';
import { MinistoresClient, type ProductInfo, type StoreInfo } from '../catalog/ministores.client.js';
import type { Actor } from '../common/actor.js';
import { DRIZZLE } from '../database/database.constants.js';
import type { Database, DbOrTx } from '../database/database.module.js';
import { type Cart, type CartItem, cartItems, carts } from '../database/schema.js';
import { centsToDecimal } from '../domain/money.js';
import { type AddCartItemDto, MAX_ITEMS_PER_CART, MAX_QUANTITY } from './dto/cart.dto.js';
import { type CartView, toCartView } from './views.js';

const isUniqueViolation = (err: unknown): boolean => {
  let cur: unknown = err;
  for (let i = 0; i < 4 && cur && typeof cur === 'object'; i++) {
    if ((cur as { code?: string }).code === '23505') return true;
    cur = (cur as { cause?: unknown }).cause;
  }
  return false;
};

/** ¿Se puede vender ahora este producto? Devuelve el motivo si no. */
export function unavailableReason(product: ProductInfo | null): string | null {
  if (!product) return 'ya no existe';
  if (product.status !== 'published') return 'no está publicado';
  if (product.stock === 'sold_out') return 'está agotado';
  return null;
}

/**
 * Carritos del comprador: UNO activo por tienda (índice único parcial). El precio de
 * cada línea es el vigente en ministores al agregar; al pagar se vuelve a verificar.
 * Todo se filtra por el usuario (x-user-id): un carrito ajeno responde 404.
 */
@Injectable()
export class CartsService {
  constructor(
    @Inject(DRIZZLE) private readonly db: Database,
    private readonly ministores: MinistoresClient,
  ) {}

  async listActive(actor: Actor): Promise<CartView[]> {
    const rows = await this.db
      .select()
      .from(carts)
      .where(and(eq(carts.userId, actor.userId), eq(carts.status, 'active')))
      .orderBy(desc(carts.updatedAt), desc(carts.id));
    if (rows.length === 0) return [];
    const items = await this.db
      .select()
      .from(cartItems)
      .where(inArray(cartItems.cartId, rows.map((c) => c.id)))
      .orderBy(asc(cartItems.createdAt), asc(cartItems.id));
    return rows.map((c) => toCartView(c, items.filter((i) => i.cartId === c.id)));
  }

  async get(actor: Actor, cartId: number): Promise<CartView> {
    const cart = await this.findActiveOwned(this.db, actor.userId, cartId);
    return toCartView(cart, await this.itemsOf(this.db, cart.id));
  }

  /**
   * Agrega (o suma) un producto al carrito de su tienda, creándolo si hace falta. La
   * tienda debe estar activa y el producto publicado y con existencias (según ministores).
   */
  async addItem(actor: Actor, dto: AddCartItemDto): Promise<CartView> {
    const [store, product] = await Promise.all([
      this.ministores.getStore(dto.storeId, actor.correlationId),
      this.ministores.getProduct(dto.storeId, dto.productId, actor.correlationId),
    ]);
    this.assertStoreSells(store);
    const reason = unavailableReason(product);
    if (reason) throw new ConflictException(`El producto ${reason}.`);
    const p = product as ProductInfo;
    const s = store as StoreInfo;

    // Un reintento cubre la carrera de dos "agregar" simultáneos creando el carrito.
    for (let attempt = 1; ; attempt++) {
      try {
        const cartId = await this.db.transaction(async (tx) => {
          const cart = await this.activeCartFor(tx, actor, s);
          const [existing] = await tx
            .select()
            .from(cartItems)
            .where(and(eq(cartItems.cartId, cart.id), eq(cartItems.productId, p.id)))
            .for('update')
            .limit(1);
          const snapshot = {
            name: p.name.slice(0, 120),
            unitName: p.unitName?.slice(0, 60) ?? null,
            imageUrl: p.imageUrl,
            unitPrice: centsToDecimal(p.priceCents),
            updatedAt: new Date(),
            updatedBy: actor.userId,
          };
          if (existing) {
            const quantity = existing.quantity + dto.quantity;
            if (quantity > MAX_QUANTITY) {
              throw new BadRequestException(`La cantidad máxima por producto es ${MAX_QUANTITY}.`);
            }
            await tx.update(cartItems).set({ ...snapshot, quantity }).where(eq(cartItems.id, existing.id));
          } else {
            const [{ n }] = await tx
              .select({ n: sql<number>`count(*)`.mapWith(Number) })
              .from(cartItems)
              .where(eq(cartItems.cartId, cart.id));
            if (n >= MAX_ITEMS_PER_CART) {
              throw new ConflictException(`Un carrito admite hasta ${MAX_ITEMS_PER_CART} productos distintos.`);
            }
            await tx.insert(cartItems).values({
              ...snapshot,
              cartId: cart.id,
              productId: p.id,
              quantity: dto.quantity,
              createdBy: actor.userId,
            });
          }
          await this.touch(tx, cart.id, actor.userId);
          return cart.id;
        });
        return this.get(actor, cartId);
      } catch (err) {
        if (attempt < 2 && isUniqueViolation(err)) continue;
        throw err;
      }
    }
  }

  async updateItem(actor: Actor, cartId: number, itemId: number, quantity: number): Promise<CartView> {
    await this.db.transaction(async (tx) => {
      await this.findActiveOwned(tx, actor.userId, cartId, true);
      const updated = await tx
        .update(cartItems)
        .set({ quantity, updatedAt: new Date(), updatedBy: actor.userId })
        .where(and(eq(cartItems.id, itemId), eq(cartItems.cartId, cartId)))
        .returning({ id: cartItems.id });
      if (updated.length === 0) throw new NotFoundException('El producto no está en este carrito.');
      await this.touch(tx, cartId, actor.userId);
    });
    return this.get(actor, cartId);
  }

  /** Quita una línea. Si el carrito queda vacío, se elimina. */
  async removeItem(actor: Actor, cartId: number, itemId: number): Promise<void> {
    await this.db.transaction(async (tx) => {
      await this.findActiveOwned(tx, actor.userId, cartId, true);
      const removed = await tx
        .delete(cartItems)
        .where(and(eq(cartItems.id, itemId), eq(cartItems.cartId, cartId)))
        .returning({ id: cartItems.id });
      if (removed.length === 0) throw new NotFoundException('El producto no está en este carrito.');
      const [{ n }] = await tx
        .select({ n: sql<number>`count(*)`.mapWith(Number) })
        .from(cartItems)
        .where(eq(cartItems.cartId, cartId));
      if (n === 0) await tx.delete(carts).where(eq(carts.id, cartId));
      else await this.touch(tx, cartId, actor.userId);
    });
  }

  /** Vacía y elimina el carrito activo. */
  async remove(actor: Actor, cartId: number): Promise<void> {
    await this.db.transaction(async (tx) => {
      await this.findActiveOwned(tx, actor.userId, cartId, true);
      await tx.delete(carts).where(eq(carts.id, cartId));
    });
  }

  // --- usados también por el checkout ---------------------------------------

  /** Carrito ACTIVO del usuario, o 404. Con `lock` toma un bloqueo de fila (FOR UPDATE). */
  async findActiveOwned(db: DbOrTx, userId: number, cartId: number, lock = false): Promise<Cart> {
    const base = db
      .select()
      .from(carts)
      .where(and(eq(carts.id, cartId), eq(carts.userId, userId), eq(carts.status, 'active')))
      .limit(1);
    const [cart] = lock ? await base.for('update') : await base;
    if (!cart) throw new NotFoundException('El carrito no existe o ya se pagó.');
    return cart;
  }

  itemsOf(db: DbOrTx, cartId: number): Promise<CartItem[]> {
    return db
      .select()
      .from(cartItems)
      .where(eq(cartItems.cartId, cartId))
      .orderBy(asc(cartItems.createdAt), asc(cartItems.id));
  }

  /** La tienda debe existir y estar activa para venderle. */
  assertStoreSells(store: StoreInfo | null): void {
    if (!store) throw new NotFoundException('La tienda no existe.');
    if (store.status !== 'active') throw new ConflictException('La tienda no está disponible en este momento.');
  }

  // --- internos --------------------------------------------------------------

  /** Carrito activo del usuario para esa tienda (lo crea si no hay) y refresca la foto de la tienda. */
  private async activeCartFor(tx: DbOrTx, actor: Actor, store: StoreInfo): Promise<Cart> {
    const storeSnapshot = {
      storeName: store.name.slice(0, 80),
      storeLogoUrl: store.logoUrl,
      storeAccentColor: store.accentColor && /^#[0-9A-Fa-f]{6}$/.test(store.accentColor) ? store.accentColor : null,
    };
    const [existing] = await tx
      .select()
      .from(carts)
      .where(and(eq(carts.userId, actor.userId), eq(carts.storeId, store.id), eq(carts.status, 'active')))
      .for('update')
      .limit(1);
    if (existing) {
      await tx.update(carts).set(storeSnapshot).where(eq(carts.id, existing.id));
      return { ...existing, ...storeSnapshot };
    }
    const [created] = await tx
      .insert(carts)
      .values({
        ...storeSnapshot,
        userId: actor.userId,
        buyerProfileId: actor.profileId,
        storeId: store.id,
        createdBy: actor.userId,
        updatedBy: actor.userId,
      })
      .returning();
    return created;
  }

  private async touch(tx: DbOrTx, cartId: number, userId: number) {
    await tx.update(carts).set({ updatedAt: new Date(), updatedBy: userId }).where(eq(carts.id, cartId));
  }
}
