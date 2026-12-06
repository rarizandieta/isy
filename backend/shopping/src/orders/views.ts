import type {
  ActorRole,
  AddressSnapshot,
  FulfillmentType,
  Order,
  OrderEvent,
  OrderItem,
  OrderStatus,
  PaymentMethod,
} from '../database/schema.js';
import { decimalToNumber } from '../domain/money.js';
import type { OrderAction, OrderRole } from '../domain/order-state.js';

/** Pedido en listados. */
export interface OrderListItem {
  id: number;
  orderNumber: string;
  storeId: number;
  storeName: string;
  storeLogoUrl: string | null;
  status: OrderStatus;
  fulfillmentType: FulfillmentType;
  paymentMethod: PaymentMethod;
  total: number;
  currencyCode: string;
  itemsCount: number;
  createdAt: string;
  updatedAt: string;
}

export interface OrderItemView {
  productId: number;
  name: string;
  unitName: string | null;
  imageUrl: string | null;
  unitPrice: number;
  quantity: number;
  lineTotal: number;
}

export interface OrderEventView {
  status: OrderStatus;
  at: string;
  note: string | null;
  by: ActorRole;
}

export interface OrderDetail extends OrderListItem {
  subtotal: number;
  deliveryFee: number;
  deliveryAddress: AddressSnapshot | null;
  notes: string | null;
  paymentReference: string | null;
  items: OrderItemView[];
  history: OrderEventView[];
  /** Rol de quien consulta en este pedido. */
  role: OrderRole;
  /** Acciones que puede ejecutar ahora (la app muestra solo estos botones). */
  allowedActions: OrderAction[];
}

export interface OrderCounts {
  active: number;
  completed: number;
  cancelled: number;
}

export interface OrderPage {
  items: OrderListItem[];
  /** Totales por grupo, sin importar el filtro aplicado. */
  counts: OrderCounts;
  limit: number;
  offset: number;
}

const n = (v: string): number => decimalToNumber(v) ?? 0;

export const toOrderListItem = (o: Order, itemsCount: number): OrderListItem => ({
  id: o.id,
  orderNumber: o.orderNumber,
  storeId: o.storeId,
  storeName: o.storeName,
  storeLogoUrl: o.storeLogoUrl,
  status: o.status,
  fulfillmentType: o.fulfillmentType,
  paymentMethod: o.paymentMethod,
  total: n(o.total),
  currencyCode: o.currencyCode,
  itemsCount,
  createdAt: o.createdAt.toISOString(),
  updatedAt: o.updatedAt.toISOString(),
});

export const toOrderDetail = (
  o: Order,
  items: OrderItem[],
  events: OrderEvent[],
  role: OrderRole,
  allowed: OrderAction[],
): OrderDetail => ({
  ...toOrderListItem(o, items.reduce((s, i) => s + i.quantity, 0)),
  subtotal: n(o.subtotal),
  deliveryFee: n(o.deliveryFee),
  deliveryAddress: o.deliveryAddress ?? null,
  notes: o.notes,
  paymentReference: o.paymentReference,
  items: items.map((i) => ({
    productId: i.productId,
    name: i.name,
    unitName: i.unitName,
    imageUrl: i.imageUrl,
    unitPrice: n(i.unitPrice),
    quantity: i.quantity,
    lineTotal: n(i.lineTotal),
  })),
  history: events.map((e) => ({ status: e.status, at: e.at.toISOString(), note: e.note, by: e.actorRole })),
  role,
  allowedActions: allowed,
});
