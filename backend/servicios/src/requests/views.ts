import type { FieldType, RequestStatus, ServiceFlow, ServiceMode } from '../database/schema.js';
import type { RequestAction, RequestRole } from '../domain/request-state.js';

export interface FileView {
  id: number;
  fileName: string;
  mimeType: string;
  sizeBytes: number;
}

export interface AnswerView {
  fieldId: number | null;
  label: string;
  type: FieldType;
  /** toggle: "true"/"false"; archivos: null (ver `files`). */
  value: string | null;
  files: FileView[];
}

export interface EventView {
  status: RequestStatus;
  at: string;
  note: string | null;
}

/** Solicitud en listados (sin respuestas ni línea de tiempo). */
export interface RequestListItem {
  id: number;
  pageId: number;
  pageName: string;
  offeringId: number;
  offeringName: string;
  unit: string;
  flow: ServiceFlow;
  status: RequestStatus;
  mode: ServiceMode | null;
  scheduledAt: string | null;
  estimate: number | null;
  quote: number | null;
  /** Precio vigente: la cotización si existe, si no el estimado. */
  total: number | null;
  clientName: string | null;
  fileCount: number;
  createdAt: string;
  updatedAt: string;
}

export interface RequestDetail extends RequestListItem {
  note: string | null;
  answers: AnswerView[];
  history: EventView[];
  /** Rol del que consulta en esta solicitud. */
  role: RequestRole;
  /** Acciones que puede ejecutar ahora (la app muestra solo estos botones). */
  allowedActions: RequestAction[];
}

export interface RequestCounts {
  new: number;
  active: number;
  closed: number;
}

export interface RequestPage {
  items: RequestListItem[];
  /** Totales por grupo, sin importar el filtro de grupo aplicado. */
  counts: RequestCounts;
  limit: number;
  offset: number;
}
