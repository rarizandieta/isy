import { sql } from 'drizzle-orm';
import {
  boolean,
  check,
  customType,
  index,
  integer,
  jsonb,
  numeric,
  pgEnum,
  pgTable,
  serial,
  text,
  timestamp,
  uniqueIndex,
  varchar,
} from 'drizzle-orm/pg-core';

/**
 * Esquema de la base `shopping` (direcciones del comprador, carritos por tienda y
 * pedidos).
 *
 * - Todo lo del comprador es del USUARIO (`user_id` = x-user-id); `buyer_profile_id`
 *   guarda con qué perfil comprador se hizo (informativo). Comprar exige el perfil
 *   comprador activo.
 * - Tiendas y productos viven en ministores: aquí solo hay referencias LÓGICAS (sin FK
 *   entre bases) y FOTOS (snapshots) de nombre/precio/imagen. El precio NUNCA lo manda la
 *   app: se consulta a ministores al agregar y otra vez al pagar.
 * - `seller_profile_id` del pedido = dueño de la tienda al comprar: es quien lo atiende.
 * - Montos en NUMERIC(12,2) (Drizzle los devuelve como string; se opera en centavos).
 */

// --- Enums de Postgres -------------------------------------------------------
export const addressType = pgEnum('address_type', ['home', 'work', 'other']);
export const cartStatus = pgEnum('cart_status', ['active', 'checked_out']);
/** Mismo vocabulario que las opciones de entrega de ministores. */
export const fulfillmentType = pgEnum('fulfillment_type', ['pickup', 'delivery', 'shipping']);
/** Mismo vocabulario que los métodos de pago de ministores. */
export const paymentMethod = pgEnum('payment_method', ['cash', 'transfer', 'card']);
export const orderStatus = pgEnum('order_status', [
  'pending_payment',
  'payment_submitted',
  'payment_verified',
  'confirmed',
  'preparing',
  'ready_for_pickup',
  'out_for_delivery',
  'shipped',
  'delivered',
  'cancelled',
  'rejected',
]);
export const actorRole = pgEnum('order_actor_role', ['buyer', 'seller']);

/** Foto de la dirección de entrega al momento de pagar (el pedido no depende de ediciones posteriores). */
export interface AddressSnapshot {
  label: string;
  contactName: string;
  phone: string | null;
  country: string;
  state: string | null;
  city: string | null;
  zone: string | null;
  addressLine1: string;
  addressLine2: string | null;
  reference: string | null;
  latitude: number | null;
  longitude: number | null;
}

/** Columnas de auditoría presentes en TODAS las tablas (`*_by` = id de usuario de identity). */
const auditColumns = {
  createdAt: timestamp('created_at', { withTimezone: true }).notNull().defaultNow(),
  createdBy: integer('created_by'),
  updatedAt: timestamp('updated_at', { withTimezone: true }).notNull().defaultNow(),
  updatedBy: integer('updated_by'),
};

/** NUMERIC(12,2) para dinero. */
const money = (name: string) => numeric(name, { precision: 12, scale: 2 });

/** Evita que Drizzle convierta las coordenadas: se guardan exactas y se exponen como número. */
const coordinate = customType<{ data: string; driverData: string }>({
  dataType() {
    return 'numeric(10, 7)';
  },
});

// --- buyer_addresses ---------------------------------------------------------
export const buyerAddresses = pgTable(
  'buyer_addresses',
  {
    id: serial('id').primaryKey(),
    userId: integer('user_id').notNull(),
    label: varchar('label', { length: 80 }).notNull(),
    addressType: addressType('address_type').notNull().default('home'),
    contactName: varchar('contact_name', { length: 120 }).notNull(),
    phone: varchar('phone', { length: 30 }),
    country: varchar('country', { length: 80 }).notNull().default('Guatemala'),
    state: varchar('state', { length: 80 }),
    city: varchar('city', { length: 80 }),
    zone: varchar('zone', { length: 120 }),
    addressLine1: varchar('address_line1', { length: 250 }).notNull(),
    addressLine2: varchar('address_line2', { length: 250 }),
    reference: varchar('reference', { length: 300 }),
    latitude: coordinate('latitude'),
    longitude: coordinate('longitude'),
    isDefault: boolean('is_default').notNull().default(false),
    deletedAt: timestamp('deleted_at', { withTimezone: true }),
    ...auditColumns,
  },
  (t) => [
    index('buyer_addresses_user_idx').on(t.userId),
    // A lo sumo UNA dirección predeterminada viva por usuario.
    uniqueIndex('buyer_addresses_one_default_idx')
      .on(t.userId)
      .where(sql`${t.isDefault} AND ${t.deletedAt} IS NULL`),
    check(
      'buyer_addresses_coords_chk',
      sql`(${t.latitude} IS NULL) = (${t.longitude} IS NULL)
        AND (${t.latitude} IS NULL OR ${t.latitude} BETWEEN -90 AND 90)
        AND (${t.longitude} IS NULL OR ${t.longitude} BETWEEN -180 AND 180)`,
    ),
  ],
);

// --- carts (uno ACTIVO por comprador y tienda) -------------------------------
export const carts = pgTable(
  'carts',
  {
    id: serial('id').primaryKey(),
    userId: integer('user_id').notNull(),
    buyerProfileId: integer('buyer_profile_id').notNull(),
    storeId: integer('store_id').notNull(),
    // Foto de la tienda (se refresca cada vez que se agrega algo).
    storeName: varchar('store_name', { length: 80 }).notNull(),
    storeLogoUrl: text('store_logo_url'),
    storeAccentColor: varchar('store_accent_color', { length: 7 }),
    status: cartStatus('status').notNull().default('active'),
    ...auditColumns,
  },
  (t) => [
    index('carts_user_status_idx').on(t.userId, t.status),
    uniqueIndex('carts_one_active_per_store_idx')
      .on(t.userId, t.storeId)
      .where(sql`${t.status} = 'active'`),
  ],
);

// --- cart_items --------------------------------------------------------------
export const cartItems = pgTable(
  'cart_items',
  {
    id: serial('id').primaryKey(),
    cartId: integer('cart_id')
      .notNull()
      .references(() => carts.id, { onDelete: 'cascade' }),
    productId: integer('product_id').notNull(),
    // Foto del producto (precio vigente la última vez que se consultó a ministores).
    name: varchar('name', { length: 120 }).notNull(),
    unitName: varchar('unit_name', { length: 60 }),
    imageUrl: text('image_url'),
    unitPrice: money('unit_price').notNull(),
    quantity: integer('quantity').notNull(),
    ...auditColumns,
  },
  (t) => [
    uniqueIndex('cart_items_cart_product_idx').on(t.cartId, t.productId),
    check('cart_items_quantity_chk', sql`${t.quantity} BETWEEN 1 AND 999`),
    check('cart_items_price_chk', sql`${t.unitPrice} >= 0`),
  ],
);

// --- orders ------------------------------------------------------------------
export const orders = pgTable(
  'orders',
  {
    id: serial('id').primaryKey(),
    // ISY-AAAAMMDD-000123 (derivado del id: único y sin azar).
    orderNumber: varchar('order_number', { length: 30 }).notNull(),
    userId: integer('user_id').notNull(),
    buyerProfileId: integer('buyer_profile_id').notNull(),
    storeId: integer('store_id').notNull(),
    // Perfil vendedor dueño de la tienda al comprar: quien atiende el pedido.
    sellerProfileId: integer('seller_profile_id').notNull(),
    storeName: varchar('store_name', { length: 80 }).notNull(),
    storeLogoUrl: text('store_logo_url'),
    // SET NULL: el pedido sobrevive aunque el carrito se borre.
    cartId: integer('cart_id').references(() => carts.id, { onDelete: 'set null' }),
    fulfillmentType: fulfillmentType('fulfillment_type').notNull(),
    paymentMethod: paymentMethod('payment_method').notNull(),
    status: orderStatus('status').notNull().default('pending_payment'),
    currencyCode: varchar('currency_code', { length: 3 }).notNull().default('GTQ'),
    subtotal: money('subtotal').notNull(),
    deliveryFee: money('delivery_fee').notNull().default('0'),
    total: money('total').notNull(),
    deliveryAddress: jsonb('delivery_address').$type<AddressSnapshot>(),
    notes: varchar('notes', { length: 500 }),
    // Referencia del pago (número de transferencia / voucher) que reporta el comprador.
    paymentReference: varchar('payment_reference', { length: 120 }),
    // Reintentos seguros del checkout (cabecera Idempotency-Key), únicos por usuario.
    idempotencyKey: varchar('idempotency_key', { length: 80 }),
    ...auditColumns,
  },
  (t) => [
    uniqueIndex('orders_number_idx').on(t.orderNumber),
    uniqueIndex('orders_user_idempotency_idx')
      .on(t.userId, t.idempotencyKey)
      .where(sql`${t.idempotencyKey} IS NOT NULL`),
    index('orders_user_created_idx').on(t.userId, t.createdAt),
    index('orders_seller_status_idx').on(t.sellerProfileId, t.status, t.createdAt),
    check('orders_amounts_chk', sql`${t.subtotal} >= 0 AND ${t.deliveryFee} >= 0 AND ${t.total} = ${t.subtotal} + ${t.deliveryFee}`),
    check(
      'orders_address_chk',
      sql`(${t.fulfillmentType} = 'pickup') OR (${t.deliveryAddress} IS NOT NULL)`,
    ),
  ],
);

// --- order_items (snapshot de lo comprado) -----------------------------------
export const orderItems = pgTable(
  'order_items',
  {
    id: serial('id').primaryKey(),
    orderId: integer('order_id')
      .notNull()
      .references(() => orders.id, { onDelete: 'cascade' }),
    productId: integer('product_id').notNull(),
    name: varchar('name', { length: 120 }).notNull(),
    unitName: varchar('unit_name', { length: 60 }),
    imageUrl: text('image_url'),
    unitPrice: money('unit_price').notNull(),
    quantity: integer('quantity').notNull(),
    lineTotal: money('line_total').notNull(),
    ...auditColumns,
  },
  (t) => [
    index('order_items_order_idx').on(t.orderId),
    check('order_items_quantity_chk', sql`${t.quantity} BETWEEN 1 AND 999`),
    check('order_items_total_chk', sql`${t.lineTotal} = ${t.unitPrice} * ${t.quantity}`),
  ],
);

// --- order_events (línea de tiempo) ------------------------------------------
export const orderEvents = pgTable(
  'order_events',
  {
    id: serial('id').primaryKey(),
    orderId: integer('order_id')
      .notNull()
      .references(() => orders.id, { onDelete: 'cascade' }),
    status: orderStatus('status').notNull(),
    note: varchar('note', { length: 500 }),
    actorRole: actorRole('actor_role').notNull(),
    actorProfileId: integer('actor_profile_id'),
    at: timestamp('at', { withTimezone: true }).notNull().defaultNow(),
    ...auditColumns,
  },
  (t) => [index('order_events_order_idx').on(t.orderId, t.at)],
);

// Tipos inferidos de las filas.
export type BuyerAddress = typeof buyerAddresses.$inferSelect;
export type Cart = typeof carts.$inferSelect;
export type CartItem = typeof cartItems.$inferSelect;
export type Order = typeof orders.$inferSelect;
export type OrderItem = typeof orderItems.$inferSelect;
export type OrderEvent = typeof orderEvents.$inferSelect;
export type AddressType = (typeof addressType.enumValues)[number];
export type FulfillmentType = (typeof fulfillmentType.enumValues)[number];
export type PaymentMethod = (typeof paymentMethod.enumValues)[number];
export type OrderStatus = (typeof orderStatus.enumValues)[number];
export type ActorRole = (typeof actorRole.enumValues)[number];
