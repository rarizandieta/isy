import type {
  FieldOptionJson,
  FieldType,
  OfferingStatus,
  PaymentMethod,
  PricingModel,
  ServiceField,
  ServiceFlow,
  ServiceMode,
  ServiceOffering,
  ServicePage,
} from '../database/schema.js';
import { toNumber } from '../domain/pricing.js';

/** Campo del formulario tal como lo ve el cliente y el editor. */
export interface FieldView {
  id: number;
  label: string;
  type: FieldType;
  isRequired: boolean;
  hint: string | null;
  options: FieldOptionJson[];
  isQuantity: boolean;
  position: number;
}

export interface OfferingView {
  id: number;
  pageId: number;
  name: string;
  description: string | null;
  flow: ServiceFlow;
  pricing: PricingModel;
  price: number | null;
  unit: string;
  durationMinutes: number | null;
  isFeatured: boolean;
  status: OfferingStatus;
  publishedAt: string | null;
  position: number;
  fields: FieldView[];
  createdAt: string;
  updatedAt: string;
}

export interface PageStats {
  offeringCount: number;
  publishedCount: number;
  /** Solicitudes nuevas sin atender (solo para el dueño). */
  newRequestCount: number;
}

export interface PageView {
  id: number;
  providerProfileId: number;
  name: string;
  tagline: string | null;
  description: string | null;
  category: string;
  accentColor: string;
  isAvailable: boolean;
  schedule: string | null;
  /** Texto libre heredado (ya no se edita); la cobertura vigente está en `coverageZones` / `coverageSectors`. */
  zone: string | null;
  /** Condados cubiertos completos (solo con la modalidad `at_client`). */
  coverageZones: Array<{ id: number; name: string }>;
  /** Sectores cubiertos individualmente. */
  coverageSectors: Array<{ id: number; zoneId: number; zoneName: string; name: string }>;
  /** URL relativa pública del logo (`/service-images/:id`) o null. */
  logoUrl: string | null;
  /** URL relativa pública de la portada o null. */
  coverUrl: string | null;
  modes: ServiceMode[];
  paymentMethods: PaymentMethod[];
  /** ¿El perfil ACTIVO es el dueño? (puede administrar la página ahora). */
  isOwner: boolean;
  /** ¿La página es de este usuario (aunque tenga otro perfil activo)? */
  isMine: boolean;
  createdAt: string;
  updatedAt: string;
  stats?: PageStats;
  offerings?: OfferingView[];
}

/** Ruta pública relativa de una imagen de página (la app antepone la base del gateway). */
export const imageUrl = (id: number | null): string | null => (id == null ? null : `/service-images/${id}`);

export const toFieldView = (f: ServiceField): FieldView => ({
  id: f.id,
  label: f.label,
  type: f.type,
  isRequired: f.isRequired,
  hint: f.hint,
  options: f.options ?? [],
  isQuantity: f.isQuantity,
  position: f.position,
});

export const toOfferingView = (o: ServiceOffering, fields: ServiceField[]): OfferingView => ({
  id: o.id,
  pageId: o.pageId,
  name: o.name,
  description: o.description,
  flow: o.flow,
  pricing: o.pricing,
  price: toNumber(o.price),
  unit: o.unit,
  durationMinutes: o.durationMinutes,
  isFeatured: o.isFeatured,
  status: o.status,
  publishedAt: o.publishedAt?.toISOString() ?? null,
  position: o.position,
  fields: fields.map(toFieldView),
  createdAt: o.createdAt.toISOString(),
  updatedAt: o.updatedAt.toISOString(),
});

export const toPageView = (p: ServicePage, viewer: { profileId: number; userId: number }): PageView => ({
  id: p.id,
  providerProfileId: p.providerProfileId,
  name: p.name,
  tagline: p.tagline,
  description: p.description,
  category: p.category,
  accentColor: p.accentColor,
  isAvailable: p.isAvailable,
  schedule: p.schedule,
  zone: p.zone,
  // Los nombres los resuelve PagesService contra el catálogo de ministores (ver CoverageCatalog).
  coverageZones: [],
  coverageSectors: [],
  logoUrl: imageUrl(p.logoImageId),
  coverUrl: imageUrl(p.coverImageId),
  modes: p.modes,
  paymentMethods: p.paymentMethods,
  isOwner: p.providerProfileId === viewer.profileId,
  isMine: p.providerUserId === viewer.userId,
  createdAt: p.createdAt.toISOString(),
  updatedAt: p.updatedAt.toISOString(),
});
