import type { RequestStatus, ServiceFlow } from '../database/schema.js';

/**
 * Máquina de estados de una solicitud.
 *
 *   pending ──quote──► quoted ──accept(cliente)──► accepted ──start──► in_progress ──ready──► ready ──complete──► completed
 *      │  └─accept(proveedor, cita/pedido)────────────▲
 *      ├─reject(proveedor)──► rejected
 *      └─cancel(cliente, también desde quoted/accepted)──► cancelled
 */
export const REQUEST_ACTIONS = ['quote', 'accept', 'reject', 'start', 'ready', 'complete', 'cancel'] as const;
export type RequestAction = (typeof REQUEST_ACTIONS)[number];

export type RequestRole = 'provider' | 'client';

/** Estados finales: ya no admiten más acciones. */
export const CLOSED_STATUSES: RequestStatus[] = ['completed', 'rejected', 'cancelled'];
export const ACTIVE_STATUSES: RequestStatus[] = ['quoted', 'accepted', 'in_progress', 'ready'];

/** Agrupaciones que usa la app (Nuevas / En curso / Cerradas). */
export const STATUS_GROUPS = {
  new: ['pending'] as RequestStatus[],
  active: ACTIVE_STATUSES,
  closed: CLOSED_STATUSES,
};
export type StatusGroup = keyof typeof STATUS_GROUPS;

interface Rule {
  role: RequestRole;
  from: RequestStatus[];
  to: RequestStatus;
  /** Si se indica, solo aplica a esos flujos de atención. */
  flows?: ServiceFlow[];
}

const RULES: Record<RequestAction, Rule[]> = {
  quote: [{ role: 'provider', from: ['pending'], to: 'quoted', flows: ['quote'] }],
  accept: [
    { role: 'provider', from: ['pending'], to: 'accepted', flows: ['booking', 'order'] },
    { role: 'client', from: ['quoted'], to: 'accepted' },
  ],
  reject: [{ role: 'provider', from: ['pending'], to: 'rejected' }],
  start: [{ role: 'provider', from: ['accepted'], to: 'in_progress' }],
  ready: [{ role: 'provider', from: ['in_progress'], to: 'ready' }],
  complete: [{ role: 'provider', from: ['ready'], to: 'completed' }],
  cancel: [{ role: 'client', from: ['pending', 'quoted', 'accepted'], to: 'cancelled' }],
};

export type TransitionResult =
  | { ok: true; from: RequestStatus; to: RequestStatus }
  | { ok: false; reason: 'forbidden' | 'invalid_state'; message: string };

/** Resuelve si `role` puede ejecutar `action` sobre una solicitud en su estado actual. */
export function resolveTransition(
  action: RequestAction,
  role: RequestRole,
  request: { status: RequestStatus; flow: ServiceFlow },
): TransitionResult {
  const mine = RULES[action].filter((r) => r.role === role);
  if (mine.length === 0) {
    return { ok: false, reason: 'forbidden', message: `Tu rol (${role}) no puede ejecutar la acción "${action}".` };
  }
  const rule = mine.find((r) => r.from.includes(request.status) && (!r.flows || r.flows.includes(request.flow)));
  if (!rule) {
    return {
      ok: false,
      reason: 'invalid_state',
      message: `No se puede ejecutar "${action}" sobre una solicitud ${request.status} de flujo ${request.flow}.`,
    };
  }
  return { ok: true, from: request.status, to: rule.to };
}

/** Acciones que `role` puede ejecutar ahora (para que la app muestre solo botones válidos). */
export function allowedActions(
  role: RequestRole,
  request: { status: RequestStatus; flow: ServiceFlow },
): RequestAction[] {
  return REQUEST_ACTIONS.filter((a) => resolveTransition(a, role, request).ok);
}
