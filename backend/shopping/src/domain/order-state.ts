import type { FulfillmentType, OrderStatus, PaymentMethod } from '../database/schema.js';

/**
 * Máquina de estados de un pedido. Cada acción la puede ejecutar UN rol:
 *
 *   comprador: pay (informa la referencia del pago), cancel (antes de confirmarse)
 *   vendedor:  verify_payment, confirm, reject, prepare, ready, dispatch, deliver, cancel
 *
 *   pending_payment ──pay──► payment_submitted ──verify_payment──► payment_verified ──confirm──► confirmed
 *        │  └────────confirm (solo efectivo: se cobra al entregar)─────────────────────────────▲
 *        └─reject / cancel                                                                    │
 *   confirmed ──prepare──► preparing ──ready (recoger)──► ready_for_pickup ──deliver──► delivered
 *                              ├──dispatch (entrega local)──► out_for_delivery ──deliver──┘
 *                              └──dispatch (envío nacional)─► shipped ──────────deliver──┘
 */
export const ORDER_ACTIONS = [
  'pay',
  'cancel',
  'verify_payment',
  'confirm',
  'reject',
  'prepare',
  'ready',
  'dispatch',
  'deliver',
] as const;
export type OrderAction = (typeof ORDER_ACTIONS)[number];
export type OrderRole = 'buyer' | 'seller';

/** Estados finales: ya no admiten acciones. */
export const FINAL_STATUSES: OrderStatus[] = ['delivered', 'cancelled', 'rejected'];

/** Agrupaciones de las bandejas (Activos / Completados / Cancelados). */
export const STATUS_GROUPS = {
  active: [
    'pending_payment',
    'payment_submitted',
    'payment_verified',
    'confirmed',
    'preparing',
    'ready_for_pickup',
    'out_for_delivery',
    'shipped',
  ] as OrderStatus[],
  completed: ['delivered'] as OrderStatus[],
  cancelled: ['cancelled', 'rejected'] as OrderStatus[],
};
export type StatusGroup = keyof typeof STATUS_GROUPS;

export interface OrderFacts {
  status: OrderStatus;
  fulfillmentType: FulfillmentType;
  paymentMethod: PaymentMethod;
}

interface Rule {
  role: OrderRole;
  from: OrderStatus[];
  /** Estado destino (puede depender del tipo de entrega). null = no aplica a este pedido. */
  to: (o: OrderFacts) => OrderStatus | null;
}

const RULES: Record<OrderAction, Rule[]> = {
  pay: [
    {
      role: 'buyer',
      from: ['pending_payment'],
      // En efectivo se paga al recibir: no hay referencia que reportar.
      to: (o) => (o.paymentMethod === 'cash' ? null : 'payment_submitted'),
    },
  ],
  cancel: [
    { role: 'buyer', from: ['pending_payment', 'payment_submitted'], to: () => 'cancelled' },
    { role: 'seller', from: ['payment_verified', 'confirmed', 'preparing'], to: () => 'cancelled' },
  ],
  verify_payment: [{ role: 'seller', from: ['payment_submitted'], to: () => 'payment_verified' }],
  confirm: [
    { role: 'seller', from: ['payment_verified'], to: () => 'confirmed' },
    { role: 'seller', from: ['pending_payment'], to: (o) => (o.paymentMethod === 'cash' ? 'confirmed' : null) },
  ],
  reject: [
    { role: 'seller', from: ['pending_payment', 'payment_submitted', 'payment_verified'], to: () => 'rejected' },
  ],
  prepare: [{ role: 'seller', from: ['confirmed'], to: () => 'preparing' }],
  ready: [
    { role: 'seller', from: ['preparing'], to: (o) => (o.fulfillmentType === 'pickup' ? 'ready_for_pickup' : null) },
  ],
  dispatch: [
    {
      role: 'seller',
      from: ['preparing'],
      to: (o) =>
        o.fulfillmentType === 'delivery' ? 'out_for_delivery' : o.fulfillmentType === 'shipping' ? 'shipped' : null,
    },
  ],
  deliver: [{ role: 'seller', from: ['ready_for_pickup', 'out_for_delivery', 'shipped'], to: () => 'delivered' }],
};

export type TransitionResult =
  | { ok: true; from: OrderStatus; to: OrderStatus }
  | { ok: false; reason: 'forbidden' | 'invalid_state'; message: string };

const ACTION_LABEL: Record<OrderAction, string> = {
  pay: 'informar el pago',
  cancel: 'cancelar',
  verify_payment: 'verificar el pago',
  confirm: 'confirmar',
  reject: 'rechazar',
  prepare: 'preparar',
  ready: 'marcar listo para recoger',
  dispatch: 'despachar',
  deliver: 'marcar entregado',
};

/** ¿Puede `role` ejecutar `action` sobre este pedido en su estado actual? */
export function resolveTransition(action: OrderAction, role: OrderRole, order: OrderFacts): TransitionResult {
  const mine = RULES[action].filter((r) => r.role === role);
  if (mine.length === 0) {
    const who = role === 'buyer' ? 'El comprador' : 'El vendedor';
    return { ok: false, reason: 'forbidden', message: `${who} no puede ${ACTION_LABEL[action]} un pedido.` };
  }
  for (const rule of mine) {
    if (!rule.from.includes(order.status)) continue;
    const to = rule.to(order);
    if (to) return { ok: true, from: order.status, to };
  }
  return {
    ok: false,
    reason: 'invalid_state',
    message: `No se puede ${ACTION_LABEL[action]} un pedido en estado "${order.status}".`,
  };
}

/** Acciones que `role` puede ejecutar ahora (la app muestra solo estos botones). */
export function allowedActions(role: OrderRole, order: OrderFacts): OrderAction[] {
  return ORDER_ACTIONS.filter((a) => resolveTransition(a, role, order).ok);
}
