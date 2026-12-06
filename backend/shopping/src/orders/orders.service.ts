import { randomUUID } from 'node:crypto';
import {
  BadRequestException,
  ConflictException,
  ForbiddenException,
  Inject,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { type SQL, and, asc, desc, eq, inArray, sql } from 'drizzle-orm';
import { AddressesService } from '../addresses/addresses.service.js';
import { toAddressSnapshot } from '../addresses/views.js';
import { MinistoresClient, type ProductInfo } from '../catalog/ministores.client.js';
import { CartsService, unavailableReason } from '../carts/carts.service.js';
import type { Actor } from '../common/actor.js';
import { DRIZZLE } from '../database/database.constants.js';
import type { Database } from '../database/database.module.js';
import {
  type AddressSnapshot,
  type FulfillmentType,
  type Order,
  type OrderStatus,
  cartItems,
  carts,
  orderEvents,
  orderItems,
  orders,
} from '../database/schema.js';
import { centsToDecimal, centsToNumber, toCents } from '../domain/money.js';
import {
  STATUS_GROUPS,
  type OrderAction,
  type OrderRole,
  type StatusGroup,
  allowedActions,
  resolveTransition,
} from '../domain/order-state.js';
import type { CheckoutDto, OrderActionDto } from './dto/order.dto.js';
import { type OrderDetail, type OrderPage, toOrderDetail, toOrderListItem } from './views.js';

const FULFILLMENT_LABEL: Record<FulfillmentType, string> = {
  pickup: 'recoger en tienda',
  delivery: 'entrega a domicilio',
  shipping: 'envío nacional',
};
const PAYMENT_LABEL: Record<string, string> = { cash: 'efectivo', transfer: 'transferencia', card: 'tarjeta' };
const IDEMPOTENCY_KEY = /^[A-Za-z0-9_-]{8,80}$/;

const isUniqueViolation = (err: unknown): boolean => {
  let cur: unknown = err;
  for (let i = 0; i < 4 && cur && typeof cur === 'object'; i++) {
    if ((cur as { code?: string }).code === '23505') return true;
    cur = (cur as { cause?: unknown }).cause;
  }
  return false;
};

/** "ISY-20261123-000042" (fecha de Guatemala + id: único y sin azar). */
function orderNumberFor(id: number, at: Date): string {
  const day = new Intl.DateTimeFormat('en-CA', { timeZone: 'America/Guatemala' }).format(at).replace(/-/g, '');
  return `ISY-${day}-${String(id).padStart(6, '0')}`;
}

const q = (cents: number) => `Q${centsToNumber(cents).toFixed(2)}`;

/**
 * Pedidos: checkout (comprador), bandejas del comprador y del vendedor, y acciones del
 * ciclo de vida. Quién ve y quién actúa se decide aquí:
 *  - comprador: el usuario que compró (x-user-id) con su perfil comprador activo;
 *  - vendedor: el perfil vendedor ACTIVO dueño de la tienda al comprar.
 * Para cualquier otro, el pedido "no existe" (404).
 */
@Injectable()
export class OrdersService {
  private readonly fees: Record<FulfillmentType, number>;

  constructor(
    @Inject(DRIZZLE) private readonly db: Database,
    private readonly ministores: MinistoresClient,
    private readonly carts: CartsService,
    private readonly addresses: AddressesService,
    config: ConfigService,
  ) {
    this.fees = {
      pickup: 0,
      delivery: config.getOrThrow<number>('DELIVERY_FEE_CENTS'),
      shipping: config.getOrThrow<number>('SHIPPING_FEE_CENTS'),
    };
  }

  /* ------------------------------- checkout ------------------------------ */

  /**
   * Convierte un carrito en pedido. TODO lo verifica el servidor contra ministores en
   * este momento: tienda activa y abierta, entrega y pago ofrecidos, cada producto
   * publicado y con existencias, y el precio vigente. Si el total no coincide con el
   * que vio el comprador (`expectedTotal`), responde 409 y actualiza el carrito.
   *
   * La escritura es una sola transacción con el carrito bloqueado (FOR UPDATE), así que
   * dos "pagar" simultáneos no crean dos pedidos; con `Idempotency-Key` un reintento
   * devuelve el mismo pedido.
   */
  async checkout(actor: Actor, dto: CheckoutDto, idempotencyKey?: string): Promise<OrderDetail> {
    const key = idempotencyKey?.trim() || undefined;
    if (key !== undefined && !IDEMPOTENCY_KEY.test(key)) {
      throw new BadRequestException('Idempotency-Key debe tener de 8 a 80 caracteres (letras, números, - o _).');
    }
    if (key) {
      const replay = await this.findByIdempotencyKey(actor.userId, key);
      if (replay) return this.get(actor, replay.id);
    }

    const cart = await this.carts.findActiveOwned(this.db, actor.userId, dto.cartId);
    const items = await this.carts.itemsOf(this.db, cart.id);
    if (items.length === 0) throw new BadRequestException('El carrito está vacío.');

    const store = await this.ministores.getStore(cart.storeId, actor.correlationId);
    this.carts.assertStoreSells(store);
    if (!store!.isOpen) {
      throw new ConflictException('La tienda está cerrada en este momento y no recibe pedidos.');
    }
    if (!store!.deliveryOptions.includes(dto.fulfillmentType)) {
      throw new BadRequestException(`La tienda no ofrece ${FULFILLMENT_LABEL[dto.fulfillmentType]}.`);
    }
    if (!store!.paymentMethods.includes(dto.paymentMethod)) {
      throw new BadRequestException(`La tienda no acepta pago con ${PAYMENT_LABEL[dto.paymentMethod]}.`);
    }
    if (dto.paymentMethod === 'cash' && dto.paymentReference) {
      throw new BadRequestException('El pago en efectivo no lleva referencia (se paga al recibir).');
    }

    let address: AddressSnapshot | null = null;
    if (dto.fulfillmentType !== 'pickup') {
      if (!dto.addressId) throw new BadRequestException('Elige la dirección de entrega.');
      address = toAddressSnapshot(await this.addresses.findOwned(this.db, actor.userId, dto.addressId));
    }

    // Precio y disponibilidad VIGENTES de cada producto.
    const products = await Promise.all(
      items.map((i) => this.ministores.getProduct(cart.storeId, i.productId, actor.correlationId)),
    );
    const unavailable = items
      .map((i, idx) => ({ name: i.name, reason: unavailableReason(products[idx]) }))
      .filter((x) => x.reason !== null);
    if (unavailable.length > 0) {
      throw new ConflictException(
        `Algunos productos ya no están disponibles: ${unavailable.map((u) => `${u.name} (${u.reason})`).join(', ')}. ` +
          'Quítalos del carrito para continuar.',
      );
    }
    const priced = items.map((i, idx) => ({ item: i, product: products[idx] as ProductInfo }));

    // Si cambió algún precio, el carrito queda con el vigente (la app lo verá al recargar).
    const changed = priced.filter(({ item, product }) => toCents(item.unitPrice) !== product.priceCents);
    for (const { item, product } of changed) {
      await this.db
        .update(cartItems)
        .set({ unitPrice: centsToDecimal(product.priceCents), updatedAt: new Date(), updatedBy: actor.userId })
        .where(eq(cartItems.id, item.id));
    }

    const subtotal = priced.reduce((s, { item, product }) => s + product.priceCents * item.quantity, 0);
    const fee = this.fees[dto.fulfillmentType];
    const total = subtotal + fee;
    if (toCents(dto.expectedTotal) !== total) {
      throw new ConflictException(
        `El total cambió: ahora es ${q(total)} (productos ${q(subtotal)} + envío ${q(fee)}). ` +
          'Revisa tu carrito y confirma de nuevo.',
      );
    }

    const initial: OrderStatus =
      dto.paymentMethod !== 'cash' && dto.paymentReference ? 'payment_submitted' : 'pending_payment';

    let orderId: number;
    try {
      orderId = await this.db.transaction(async (tx) => {
        // Bloquea el carrito: si otro checkout ya lo pagó, aquí ya no está activo.
        const locked = await this.carts.findActiveOwned(tx, actor.userId, cart.id, true).catch(() => null);
        if (!locked) throw new ConflictException('Este carrito ya se pagó o ya no existe.');
        const current = await this.carts.itemsOf(tx, cart.id);
        const same =
          current.length === items.length &&
          current.every((c) => items.some((i) => i.id === c.id && i.quantity === c.quantity));
        if (!same) throw new ConflictException('El carrito cambió mientras pagabas. Revísalo e inténtalo de nuevo.');

        const now = new Date();
        const [order] = await tx
          .insert(orders)
          .values({
            orderNumber: `TMP-${randomUUID()}`.slice(0, 30),
            userId: actor.userId,
            buyerProfileId: actor.profileId,
            storeId: store!.id,
            sellerProfileId: store!.sellerProfileId,
            storeName: store!.name.slice(0, 80),
            storeLogoUrl: store!.logoUrl,
            cartId: cart.id,
            fulfillmentType: dto.fulfillmentType,
            paymentMethod: dto.paymentMethod,
            status: initial,
            subtotal: centsToDecimal(subtotal),
            deliveryFee: centsToDecimal(fee),
            total: centsToDecimal(total),
            deliveryAddress: address,
            notes: dto.notes || null,
            paymentReference: initial === 'payment_submitted' ? (dto.paymentReference ?? null) : null,
            idempotencyKey: key ?? null,
            createdBy: actor.userId,
            updatedBy: actor.userId,
          })
          .returning({ id: orders.id });
        await tx.update(orders).set({ orderNumber: orderNumberFor(order.id, now) }).where(eq(orders.id, order.id));

        await tx.insert(orderItems).values(
          priced.map(({ item, product }) => ({
            orderId: order.id,
            productId: product.id,
            name: product.name.slice(0, 120),
            unitName: product.unitName?.slice(0, 60) ?? null,
            imageUrl: product.imageUrl,
            unitPrice: centsToDecimal(product.priceCents),
            quantity: item.quantity,
            lineTotal: centsToDecimal(product.priceCents * item.quantity),
            createdBy: actor.userId,
            updatedBy: actor.userId,
          })),
        );

        const events = [
          { status: 'pending_payment' as const, note: 'Pedido creado' },
          ...(initial === 'payment_submitted'
            ? [{ status: 'payment_submitted' as const, note: `Pago informado (ref. ${dto.paymentReference})` }]
            : []),
        ];
        await tx.insert(orderEvents).values(
          events.map((e) => ({
            orderId: order.id,
            status: e.status,
            note: e.note,
            actorRole: 'buyer' as const,
            actorProfileId: actor.profileId,
            at: now,
            createdBy: actor.userId,
            updatedBy: actor.userId,
          })),
        );

        await tx
          .update(carts)
          .set({ status: 'checked_out', updatedAt: now, updatedBy: actor.userId })
          .where(eq(carts.id, cart.id));
        return order.id;
      });
    } catch (err) {
      // Dos reintentos simultáneos con la misma Idempotency-Key: gana uno, el otro lo devuelve.
      if (key && isUniqueViolation(err)) {
        const replay = await this.findByIdempotencyKey(actor.userId, key);
        if (replay) return this.get(actor, replay.id);
      }
      throw err;
    }
    return this.get(actor, orderId);
  }

  /* ------------------------------ consultar ------------------------------ */

  /** Pedidos del comprador (por usuario). */
  mine(actor: Actor, group: StatusGroup | undefined, limit: number, offset: number): Promise<OrderPage> {
    return this.list(eq(orders.userId, actor.userId), group, limit, offset);
  }

  /** Pedidos recibidos por las tiendas del perfil vendedor activo. */
  received(actor: Actor, group: StatusGroup | undefined, limit: number, offset: number): Promise<OrderPage> {
    return this.list(eq(orders.sellerProfileId, actor.profileId), group, limit, offset);
  }

  async get(actor: Actor, orderId: number): Promise<OrderDetail> {
    const { order, role } = await this.loadForActor(actor, orderId);
    const [items, events] = await Promise.all([
      this.db.select().from(orderItems).where(eq(orderItems.orderId, orderId)).orderBy(asc(orderItems.id)),
      this.db
        .select()
        .from(orderEvents)
        .where(eq(orderEvents.orderId, orderId))
        .orderBy(asc(orderEvents.at), asc(orderEvents.id)),
    ]);
    return toOrderDetail(order, items, events, role, allowedActions(role, order));
  }

  /* -------------------------------- actuar ------------------------------- */

  async act(actor: Actor, orderId: number, action: OrderAction, dto: OrderActionDto): Promise<OrderDetail> {
    const { order, role } = await this.loadForActor(actor, orderId);
    const t = resolveTransition(action, role, order);
    if (!t.ok) {
      if (t.reason === 'forbidden') throw new ForbiddenException(t.message);
      throw new ConflictException(t.message);
    }
    if (action === 'pay' && !dto.reference) {
      throw new BadRequestException('Indica la referencia del pago (número de transferencia o voucher).');
    }
    const needsReason = action === 'reject' || (action === 'cancel' && role === 'seller');
    if (needsReason && !dto.note) {
      throw new BadRequestException('Indica el motivo para el comprador.');
    }

    const note =
      action === 'pay' ? `Pago informado (ref. ${dto.reference})${dto.note ? ` — ${dto.note}` : ''}` : dto.note || null;
    const changed = await this.db.transaction(async (tx) => {
      const now = new Date();
      const updated = await tx
        .update(orders)
        .set({
          status: t.to,
          ...(action === 'pay' && { paymentReference: dto.reference }),
          updatedAt: now,
          updatedBy: actor.userId,
        })
        .where(and(eq(orders.id, orderId), eq(orders.status, t.from)))
        .returning({ id: orders.id });
      if (updated.length === 0) return false;
      await tx.insert(orderEvents).values({
        orderId,
        status: t.to,
        note,
        actorRole: role,
        actorProfileId: actor.profileId,
        at: now,
        createdBy: actor.userId,
        updatedBy: actor.userId,
      });
      return true;
    });
    if (!changed) throw new ConflictException('El pedido cambió mientras lo actualizabas. Vuelve a consultarlo.');
    return this.get(actor, orderId);
  }

  /* ------------------------------- helpers ------------------------------- */

  /** Rol de quien consulta; si no es comprador ni vendedor del pedido, "no existe". */
  private async loadForActor(actor: Actor, orderId: number): Promise<{ order: Order; role: OrderRole }> {
    const [order] = await this.db.select().from(orders).where(eq(orders.id, orderId)).limit(1);
    if (!order) throw new NotFoundException('El pedido no existe.');
    let role: OrderRole | null = null;
    if (actor.profileType === 'seller' && order.sellerProfileId === actor.profileId) role = 'seller';
    else if (actor.profileType === 'buyer' && order.userId === actor.userId) role = 'buyer';
    if (!role) throw new NotFoundException('El pedido no existe.');
    return { order, role };
  }

  private async findByIdempotencyKey(userId: number, key: string): Promise<{ id: number } | undefined> {
    const [row] = await this.db
      .select({ id: orders.id })
      .from(orders)
      .where(and(eq(orders.userId, userId), eq(orders.idempotencyKey, key)))
      .limit(1);
    return row;
  }

  private async list(where: SQL, group: StatusGroup | undefined, limit: number, offset: number): Promise<OrderPage> {
    const filter = group ? and(where, inArray(orders.status, STATUS_GROUPS[group])) : where;
    const rows = await this.db
      .select()
      .from(orders)
      .where(filter)
      .orderBy(desc(orders.createdAt), desc(orders.id))
      .limit(limit)
      .offset(offset);

    const byStatus = await this.db
      .select({ status: orders.status, n: sql<number>`count(*)`.mapWith(Number) })
      .from(orders)
      .where(where)
      .groupBy(orders.status);
    const sum = (list: OrderStatus[]) => byStatus.filter((s) => list.includes(s.status)).reduce((a, s) => a + s.n, 0);

    const ids = rows.map((r) => r.id);
    const counts = ids.length
      ? await this.db
          .select({ orderId: orderItems.orderId, n: sql<number>`sum(${orderItems.quantity})`.mapWith(Number) })
          .from(orderItems)
          .where(inArray(orderItems.orderId, ids))
          .groupBy(orderItems.orderId)
      : [];

    return {
      items: rows.map((o) => toOrderListItem(o, counts.find((c) => c.orderId === o.id)?.n ?? 0)),
      counts: {
        active: sum(STATUS_GROUPS.active),
        completed: sum(STATUS_GROUPS.completed),
        cancelled: sum(STATUS_GROUPS.cancelled),
      },
      limit,
      offset,
    };
  }
}
