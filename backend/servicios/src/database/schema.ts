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
 * Esquema Drizzle de la base `servicios` — Módulo 3 (Servicios).
 *
 * Diseño genérico: el formulario de cada servicio es DATO (`service_request_fields`),
 * no columnas, así un giro nuevo no requiere cambios de esquema.
 *
 * Referencias a identity (`provider_profile_id`, `provider_user_id`,
 * `client_user_id`, `client_profile_id`) son LÓGICAS: no hay FK entre bases de datos
 * distintas. Las llena el gateway vía las cabeceras x-user-id / x-profile-id.
 *
 * Archivos adjuntos: se guardan como BLOB (`bytea`) en `service_request_files.data`.
 */

// --- Enums de Postgres -------------------------------------------------------
/** Cómo se contrata un servicio. */
export const serviceFlow = pgEnum('service_flow', ['booking', 'quote', 'order']);
/** Dónde se presta: en el local, en el domicilio del cliente o en línea. */
export const serviceMode = pgEnum('service_mode', ['in_person', 'at_client', 'online']);
/** Cómo se cobra. */
export const pricingModel = pgEnum('pricing_model', ['fixed', 'from', 'per_unit', 'quote', 'free']);
/** Tipos de campo del formulario de solicitud. */
export const fieldType = pgEnum('field_type', [
  'text',
  'long_text',
  'number',
  'choice',
  'multi_choice',
  'toggle',
  'date',
  'time',
  'address',
  'file',
  'photo',
]);
/** Ciclo de vida de una solicitud. */
export const requestStatus = pgEnum('request_status', [
  'pending',
  'quoted',
  'accepted',
  'in_progress',
  'ready',
  'completed',
  'rejected',
  'cancelled',
]);
export const offeringStatus = pgEnum('offering_status', ['draft', 'published']);
export const paymentMethod = pgEnum('payment_method', ['cash', 'transfer', 'card']);

/** Opción de un campo de selección, con costo extra opcional (por unidad). */
export interface FieldOptionJson {
  label: string;
  extra: number;
}

/** Tipo `bytea` (Buffer en Node) para guardar los archivos adjuntos. */
const bytea = customType<{ data: Buffer; driverData: Buffer }>({
  dataType() {
    return 'bytea';
  },
});

/**
 * Columnas de auditoría presentes en TODAS las tablas. `*_by` es el id del usuario
 * (identity) que actuó; sin FK porque vive en otra base.
 */
const auditColumns = {
  createdAt: timestamp('created_at', { withTimezone: true }).notNull().defaultNow(),
  createdBy: integer('created_by'),
  updatedAt: timestamp('updated_at', { withTimezone: true }).notNull().defaultNow(),
  updatedBy: integer('updated_by'),
};

// --- service_pages -----------------------------------------------------------
export const servicePages = pgTable(
  'service_pages',
  {
    id: serial('id').primaryKey(),
    // Perfil de servicios dueño de la página. UNA página por perfil (igual que ministores:
    // una tienda por perfil vendedor). Otro negocio = otro perfil en identity.
    providerProfileId: integer('provider_profile_id').notNull(),
    providerUserId: integer('provider_user_id').notNull(),
    name: varchar('name', { length: 80 }).notNull(),
    tagline: varchar('tagline', { length: 120 }),
    description: text('description'),
    category: varchar('category', { length: 60 }).notNull(),
    accentColor: varchar('accent_color', { length: 7 }).notNull().default('#1565C0'),
    isAvailable: boolean('is_available').notNull().default(true),
    schedule: varchar('schedule', { length: 120 }),
    // Texto libre HEREDADO: ya no se edita desde la app (se reemplazó por la cobertura
    // estructurada de abajo); se conserva para no perder lo que ya estaba escrito.
    zone: varchar('zone', { length: 120 }),
    // Cobertura de entrega: ids del catálogo de ministores (`/catalogs/coverage-zones`), que es
    // la fuente de verdad. Sin FK (otra base de datos). `coverageZoneIds` = condados cubiertos
    // COMPLETOS (incluye los sectores que se agreguen después); `coverageSectorIds` = sectores
    // sueltos de condados no completos. Solo aplica con la modalidad `at_client`.
    coverageZoneIds: integer('coverage_zone_ids').array().notNull().default(sql`'{}'::integer[]`),
    coverageSectorIds: integer('coverage_sector_ids').array().notNull().default(sql`'{}'::integer[]`),
    // Imágenes de identidad (ids de `service_page_images`). Sin FK para no crear un ciclo
    // con esa tabla; el servicio las mantiene (al reemplazar una, borra la anterior).
    logoImageId: integer('logo_image_id'),
    coverImageId: integer('cover_image_id'),
    modes: serviceMode('modes').array().notNull().default(sql`ARRAY['in_person']::service_mode[]`),
    paymentMethods: paymentMethod('payment_methods')
      .array()
      .notNull()
      .default(sql`ARRAY['cash']::payment_method[]`),
    // Borrado lógico: las solicitudes históricas deben seguir siendo legibles.
    deletedAt: timestamp('deleted_at', { withTimezone: true }),
    ...auditColumns,
  },
  (t) => [
    // Una página VIVA por perfil; las borradas (lógicamente) no cuentan.
    uniqueIndex('service_pages_provider_profile_unique')
      .on(t.providerProfileId)
      .where(sql`${t.deletedAt} IS NULL`),
    check('service_pages_accent_hex_chk', sql`${t.accentColor} ~ '^#[0-9A-Fa-f]{6}$'`),
    check('service_pages_modes_chk', sql`cardinality(${t.modes}) >= 1`),
    check('service_pages_payments_chk', sql`cardinality(${t.paymentMethods}) >= 1`),
  ],
);

// --- service_page_images (logo y portada como BLOB) --------------------------
export const servicePageImages = pgTable(
  'service_page_images',
  {
    id: serial('id').primaryKey(),
    pageId: integer('page_id')
      .notNull()
      .references(() => servicePages.id, { onDelete: 'cascade' }),
    // 'logo' | 'cover'
    kind: varchar('kind', { length: 5 }).notNull(),
    // El MIME lo decide el servidor (por la firma del archivo), no el cliente.
    mimeType: varchar('mime_type', { length: 30 }).notNull(),
    sizeBytes: integer('size_bytes').notNull(),
    sha256: varchar('sha256', { length: 64 }).notNull(),
    // La imagen en sí. Solo se selecciona al servirla.
    data: bytea('data').notNull(),
    ...auditColumns,
  },
  (t) => [
    index('service_page_images_page_idx').on(t.pageId),
    check('service_page_images_kind_chk', sql`${t.kind} IN ('logo','cover')`),
    check('service_page_images_size_chk', sql`${t.sizeBytes} > 0`),
  ],
);

// --- service_offerings -------------------------------------------------------
export const serviceOfferings = pgTable(
  'service_offerings',
  {
    id: serial('id').primaryKey(),
    pageId: integer('page_id')
      .notNull()
      .references(() => servicePages.id, { onDelete: 'cascade' }),
    name: varchar('name', { length: 100 }).notNull(),
    description: text('description'),
    flow: serviceFlow('flow').notNull().default('quote'),
    pricing: pricingModel('pricing').notNull().default('quote'),
    // Nulo si pricing = quote | free.
    price: numeric('price', { precision: 12, scale: 2 }),
    unit: varchar('unit', { length: 24 }).notNull().default('servicio'),
    durationMinutes: integer('duration_minutes'),
    isFeatured: boolean('is_featured').notNull().default(false),
    // Publicado => visible para los clientes y anunciado en el feed.
    status: offeringStatus('status').notNull().default('draft'),
    publishedAt: timestamp('published_at', { withTimezone: true }),
    position: integer('position').notNull().default(0),
    deletedAt: timestamp('deleted_at', { withTimezone: true }),
    ...auditColumns,
  },
  (t) => [
    index('service_offerings_page_status_idx').on(t.pageId, t.status),
    check(
      'service_offerings_price_chk',
      sql`(${t.pricing} IN ('fixed','from','per_unit') AND ${t.price} IS NOT NULL AND ${t.price} > 0)
        OR (${t.pricing} IN ('quote','free') AND ${t.price} IS NULL)`,
    ),
    check('service_offerings_duration_chk', sql`${t.durationMinutes} IS NULL OR ${t.durationMinutes} > 0`),
  ],
);

// --- service_request_fields (el formulario configurable) ---------------------
export const serviceRequestFields = pgTable(
  'service_request_fields',
  {
    id: serial('id').primaryKey(),
    offeringId: integer('offering_id')
      .notNull()
      .references(() => serviceOfferings.id, { onDelete: 'cascade' }),
    label: varchar('label', { length: 80 }).notNull(),
    type: fieldType('type').notNull(),
    isRequired: boolean('is_required').notNull().default(false),
    hint: varchar('hint', { length: 120 }),
    // [{ "label": "Color", "extra": 0.15 }] para choice / multi_choice.
    options: jsonb('options').$type<FieldOptionJson[]>().notNull().default(sql`'[]'::jsonb`),
    // Campo numérico que multiplica el estimado (ej. número de copias).
    isQuantity: boolean('is_quantity').notNull().default(false),
    position: integer('position').notNull().default(0),
    ...auditColumns,
  },
  (t) => [
    index('service_request_fields_offering_idx').on(t.offeringId, t.position),
    // A lo sumo UN campo de cantidad por servicio.
    uniqueIndex('service_request_fields_one_quantity_idx').on(t.offeringId).where(sql`${t.isQuantity}`),
    check('service_request_fields_quantity_chk', sql`NOT ${t.isQuantity} OR ${t.type} = 'number'`),
  ],
);

// --- service_requests --------------------------------------------------------
export const serviceRequests = pgTable(
  'service_requests',
  {
    id: serial('id').primaryKey(),
    pageId: integer('page_id')
      .notNull()
      .references(() => servicePages.id, { onDelete: 'restrict' }),
    // RESTRICT: se conserva el historial aunque el servicio se retire del catálogo.
    offeringId: integer('offering_id')
      .notNull()
      .references(() => serviceOfferings.id, { onDelete: 'restrict' }),
    clientUserId: integer('client_user_id').notNull(),
    clientProfileId: integer('client_profile_id').notNull(),
    // Nombre que el cliente mostró al pedir. Solo informativo: la identidad real
    // es client_user_id (viene del gateway), este texto lo manda el cliente.
    clientName: varchar('client_name', { length: 120 }),
    mode: serviceMode('mode'),
    scheduledAt: timestamp('scheduled_at', { withTimezone: true }),
    note: text('note'),
    // Estimado calculado por el servidor al enviar (nunca se acepta el del cliente).
    estimate: numeric('estimate', { precision: 12, scale: 2 }),
    // Precio enviado por el proveedor en el flujo de cotización.
    quote: numeric('quote', { precision: 12, scale: 2 }),
    status: requestStatus('status').notNull().default('pending'),
    // Snapshots: no dependen de ediciones posteriores del servicio.
    pageName: varchar('page_name', { length: 80 }).notNull(),
    offeringName: varchar('offering_name', { length: 100 }).notNull(),
    unit: varchar('unit', { length: 24 }).notNull(),
    flow: serviceFlow('flow').notNull(),
    ...auditColumns,
  },
  (t) => [
    index('service_requests_page_status_idx').on(t.pageId, t.status, t.createdAt),
    index('service_requests_client_user_idx').on(t.clientUserId, t.createdAt),
    check('service_requests_estimate_chk', sql`${t.estimate} IS NULL OR ${t.estimate} >= 0`),
    check('service_requests_quote_chk', sql`${t.quote} IS NULL OR ${t.quote} > 0`),
  ],
);

// --- service_request_answers (snapshot de las respuestas) --------------------
export const serviceRequestAnswers = pgTable(
  'service_request_answers',
  {
    id: serial('id').primaryKey(),
    requestId: integer('request_id')
      .notNull()
      .references(() => serviceRequests.id, { onDelete: 'cascade' }),
    // SET NULL: si el proveedor edita el formulario, la respuesta histórica se conserva.
    fieldId: integer('field_id').references(() => serviceRequestFields.id, { onDelete: 'set null' }),
    label: varchar('label', { length: 80 }).notNull(),
    type: fieldType('type').notNull(),
    // Respuesta serializada; nula en campos de archivos.
    value: text('value'),
    position: integer('position').notNull().default(0),
    ...auditColumns,
  },
  (t) => [index('service_request_answers_request_idx').on(t.requestId, t.position)],
);

// --- service_request_files (adjuntos como BLOB) ------------------------------
export const serviceRequestFiles = pgTable(
  'service_request_files',
  {
    id: serial('id').primaryKey(),
    requestId: integer('request_id')
      .notNull()
      .references(() => serviceRequests.id, { onDelete: 'cascade' }),
    answerId: integer('answer_id')
      .notNull()
      .references(() => serviceRequestAnswers.id, { onDelete: 'cascade' }),
    fileName: varchar('file_name', { length: 200 }).notNull(),
    mimeType: varchar('mime_type', { length: 100 }).notNull(),
    sizeBytes: integer('size_bytes').notNull(),
    // SHA-256 del contenido (integridad / detectar duplicados).
    sha256: varchar('sha256', { length: 64 }).notNull(),
    // El archivo en sí. Nunca se selecciona en listados: solo al descargar.
    data: bytea('data').notNull(),
    ...auditColumns,
  },
  (t) => [
    index('service_request_files_request_idx').on(t.requestId),
    index('service_request_files_answer_idx').on(t.answerId),
    check('service_request_files_size_chk', sql`${t.sizeBytes} > 0`),
  ],
);

// --- service_request_events (línea de tiempo) --------------------------------
export const serviceRequestEvents = pgTable(
  'service_request_events',
  {
    id: serial('id').primaryKey(),
    requestId: integer('request_id')
      .notNull()
      .references(() => serviceRequests.id, { onDelete: 'cascade' }),
    status: requestStatus('status').notNull(),
    note: text('note'),
    actorProfileId: integer('actor_profile_id'),
    at: timestamp('at', { withTimezone: true }).notNull().defaultNow(),
    ...auditColumns,
  },
  (t) => [index('service_request_events_request_idx').on(t.requestId, t.at)],
);

// Tipos inferidos de las filas.
export type ServicePage = typeof servicePages.$inferSelect;
export type ServiceOffering = typeof serviceOfferings.$inferSelect;
export type ServiceField = typeof serviceRequestFields.$inferSelect;
export type ServiceRequest = typeof serviceRequests.$inferSelect;
export type RequestStatus = (typeof requestStatus.enumValues)[number];
export type ServiceFlow = (typeof serviceFlow.enumValues)[number];
export type ServiceMode = (typeof serviceMode.enumValues)[number];
export type PricingModel = (typeof pricingModel.enumValues)[number];
export type FieldType = (typeof fieldType.enumValues)[number];
export type PaymentMethod = (typeof paymentMethod.enumValues)[number];
export type OfferingStatus = (typeof offeringStatus.enumValues)[number];
