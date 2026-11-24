import {
  BadRequestException,
  ConflictException,
  ForbiddenException,
  Inject,
  Injectable,
  NotFoundException,
  PayloadTooLargeException,
} from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { type SQL, and, asc, desc, eq, inArray, isNull, sql } from 'drizzle-orm';
import type { Actor } from '../common/actor.js';
import { DRIZZLE } from '../database/database.constants.js';
import type { Database } from '../database/database.module.js';
import {
  type ServicePage,
  type ServiceRequest,
  serviceOfferings,
  servicePages,
  serviceRequestAnswers,
  serviceRequestEvents,
  serviceRequestFields,
  serviceRequestFiles,
  serviceRequests,
} from '../database/schema.js';
import { type FieldDef, normalizeAnswers } from '../domain/form.js';
import { computeEstimate, toNumber } from '../domain/pricing.js';
import {
  ACTIVE_STATUSES,
  CLOSED_STATUSES,
  type RequestAction,
  type RequestRole,
  STATUS_GROUPS,
  type StatusGroup,
  allowedActions,
  resolveTransition,
} from '../domain/request-state.js';
import type { ActionDto, CreateRequestDto } from './dto/request.dto.js';
import type { AnswerView, FileView, RequestCounts, RequestDetail, RequestListItem, RequestPage } from './views.js';

const MAX_SCHEDULE_AHEAD_MS = 400 * 24 * 60 * 60 * 1000;

export interface ListQuery {
  group?: StatusGroup;
  pageId?: number;
  limit: number;
  offset: number;
}

@Injectable()
export class RequestsService {
  constructor(
    @Inject(DRIZZLE) private readonly db: Database,
    private readonly config: ConfigService,
  ) {}

  /* ------------------------------- crear ------------------------------ */

  /**
   * Crea una solicitud. Las reglas las impone el SERVIDOR contra la definición actual del
   * servicio: campos obligatorios, opciones válidas, modalidad, fecha de la cita y archivos.
   * El estimado también lo calcula el servidor; nunca se acepta uno del cliente.
   */
  async create(actor: Actor, dto: CreateRequestDto, files: Express.Multer.File[]): Promise<RequestDetail> {
    const maxFiles = this.config.getOrThrow<number>('MAX_FILES_PER_REQUEST');
    const maxBytes = this.config.getOrThrow<number>('MAX_REQUEST_BYTES');
    if (files.length > maxFiles) {
      throw new PayloadTooLargeException(`Se admiten hasta ${maxFiles} archivos por solicitud.`);
    }

    // Solo servicios publicados de páginas vivas (un borrador no existe para los clientes).
    const [row] = await this.db
      .select({ offering: serviceOfferings, page: servicePages })
      .from(serviceOfferings)
      .innerJoin(servicePages, eq(servicePages.id, serviceOfferings.pageId))
      .where(
        and(
          eq(serviceOfferings.id, dto.offeringId),
          eq(serviceOfferings.status, 'published'),
          isNull(serviceOfferings.deletedAt),
          isNull(servicePages.deletedAt),
        ),
      )
      .limit(1);
    if (!row) throw new NotFoundException('El servicio no existe o no está disponible.');
    const { offering, page } = row;

    if (!page.isAvailable) throw new ConflictException('El proveedor no está disponible por ahora.');
    if (page.providerUserId === actor.userId || page.providerProfileId === actor.profileId) {
      throw new ForbiddenException('No puedes solicitar tus propios servicios.');
    }

    const fieldRows = await this.db
      .select()
      .from(serviceRequestFields)
      .where(eq(serviceRequestFields.offeringId, offering.id))
      .orderBy(asc(serviceRequestFields.position), asc(serviceRequestFields.id));
    const fields: FieldDef[] = fieldRows.map((f) => ({
      id: f.id,
      label: f.label,
      type: f.type,
      isRequired: f.isRequired,
      options: f.options ?? [],
      isQuantity: f.isQuantity,
      position: f.position,
    }));

    const mode = this.resolveMode(page, dto.mode);
    const scheduledAt = this.resolveSchedule(offering.flow, dto.scheduledAt);

    const filesByField = new Map<number, Express.Multer.File[]>();
    for (const file of files) {
      if (!/^\d{1,10}$/.test(file.fieldname)) {
        throw new BadRequestException(
          `La parte multipart "${file.fieldname}" debe llamarse como el id del campo de archivos (p. ej. "12").`,
        );
      }
      const id = Number(file.fieldname);
      filesByField.set(id, [...(filesByField.get(id) ?? []), file]);
    }

    const form = normalizeAnswers(fields, dto.answers ?? [], filesByField);
    if (form.totalBytes > maxBytes) {
      throw new PayloadTooLargeException(
        `Los adjuntos suman ${(form.totalBytes / 1048576).toFixed(1)} MB; el máximo por solicitud es ${(maxBytes / 1048576).toFixed(0)} MB.`,
      );
    }

    const estimate = computeEstimate(offering.pricing, toNumber(offering.price), form.quantity, form.extrasPerUnit);

    const requestId = await this.db.transaction(async (tx) => {
      const [req] = await tx
        .insert(serviceRequests)
        .values({
          pageId: page.id,
          offeringId: offering.id,
          clientUserId: actor.userId,
          clientProfileId: actor.profileId,
          clientName: dto.clientName || null,
          mode,
          scheduledAt,
          note: dto.note || null,
          estimate: estimate === null ? null : estimate.toFixed(2),
          status: 'pending',
          pageName: page.name,
          offeringName: offering.name,
          unit: offering.unit,
          flow: offering.flow,
          createdBy: actor.userId,
          updatedBy: actor.userId,
        })
        .returning({ id: serviceRequests.id });

      await tx.insert(serviceRequestEvents).values({
        requestId: req.id,
        status: 'pending',
        actorProfileId: actor.profileId,
        createdBy: actor.userId,
        updatedBy: actor.userId,
      });

      for (const a of form.answers) {
        const [answer] = await tx
          .insert(serviceRequestAnswers)
          .values({
            requestId: req.id,
            fieldId: a.fieldId,
            label: a.label,
            type: a.type,
            value: a.value,
            position: a.position,
            createdBy: actor.userId,
            updatedBy: actor.userId,
          })
          .returning({ id: serviceRequestAnswers.id });
        for (const file of a.files) {
          await tx.insert(serviceRequestFiles).values({
            requestId: req.id,
            answerId: answer.id,
            fileName: file.fileName,
            mimeType: file.mimeType,
            sizeBytes: file.sizeBytes,
            sha256: file.sha256,
            data: file.data,
            createdBy: actor.userId,
            updatedBy: actor.userId,
          });
        }
      }
      return req.id;
    });

    return this.get(actor, requestId);
  }

  /* ------------------------------ consultar --------------------------- */

  /** Mis solicitudes como cliente (a nivel de usuario, sin importar qué perfil esté activo). */
  mine(actor: Actor, q: ListQuery): Promise<RequestPage> {
    return this.list(eq(serviceRequests.clientUserId, actor.userId), q);
  }

  /** Solicitudes recibidas por las páginas del perfil activo (bandeja del proveedor). */
  received(actor: Actor, q: ListQuery): Promise<RequestPage> {
    return this.list(
      and(
        eq(servicePages.providerProfileId, actor.profileId),
        q.pageId ? eq(serviceRequests.pageId, q.pageId) : undefined,
      ) as SQL,
      q,
    );
  }

  /** Detalle: respuestas, adjuntos (solo metadatos), línea de tiempo y acciones permitidas. */
  async get(actor: Actor, requestId: number): Promise<RequestDetail> {
    const { req, role } = await this.loadForActor(actor, requestId);

    const [answers, files, events] = await Promise.all([
      this.db
        .select()
        .from(serviceRequestAnswers)
        .where(eq(serviceRequestAnswers.requestId, requestId))
        .orderBy(asc(serviceRequestAnswers.position), asc(serviceRequestAnswers.id)),
      // Nunca se selecciona `data` fuera de la descarga.
      this.db
        .select({
          id: serviceRequestFiles.id,
          answerId: serviceRequestFiles.answerId,
          fileName: serviceRequestFiles.fileName,
          mimeType: serviceRequestFiles.mimeType,
          sizeBytes: serviceRequestFiles.sizeBytes,
        })
        .from(serviceRequestFiles)
        .where(eq(serviceRequestFiles.requestId, requestId))
        .orderBy(asc(serviceRequestFiles.id)),
      this.db
        .select()
        .from(serviceRequestEvents)
        .where(eq(serviceRequestEvents.requestId, requestId))
        .orderBy(asc(serviceRequestEvents.at), asc(serviceRequestEvents.id)),
    ]);

    const answerViews: AnswerView[] = answers.map((a) => ({
      fieldId: a.fieldId,
      label: a.label,
      type: a.type,
      value: a.value,
      files: files
        .filter((f) => f.answerId === a.id)
        .map<FileView>((f) => ({ id: f.id, fileName: f.fileName, mimeType: f.mimeType, sizeBytes: f.sizeBytes })),
    }));

    return {
      ...this.toListItem(req, files.length),
      note: req.note,
      answers: answerViews,
      history: events.map((e) => ({ status: e.status, at: e.at.toISOString(), note: e.note })),
      role,
      allowedActions: allowedActions(role, req),
    };
  }

  /** Un adjunto, con su contenido. Solo lo ven el cliente de la solicitud y el proveedor dueño de la página. */
  async getFile(actor: Actor, requestId: number, fileId: number) {
    await this.loadForActor(actor, requestId);
    const [file] = await this.db
      .select()
      .from(serviceRequestFiles)
      .where(and(eq(serviceRequestFiles.id, fileId), eq(serviceRequestFiles.requestId, requestId)))
      .limit(1);
    if (!file) throw new NotFoundException('El archivo no existe.');
    return file;
  }

  /* ------------------------------- acciones --------------------------- */

  /**
   * Ejecuta una acción del ciclo de vida. Rol y estado los valida la máquina de estados; el
   * UPDATE condicionado por el estado previo evita carreras (dos acciones a la vez).
   */
  async act(actor: Actor, requestId: number, action: RequestAction, dto: ActionDto): Promise<RequestDetail> {
    const { req, role } = await this.loadForActor(actor, requestId);
    const t = resolveTransition(action, role, req);
    if (!t.ok) {
      throw t.reason === 'forbidden' ? new ForbiddenException(t.message) : new ConflictException(t.message);
    }
    if (action === 'quote' && dto.amount === undefined) {
      throw new BadRequestException('Indica el precio de la cotización (amount).');
    }

    const to = t.to;
    const changed = await this.db.transaction(async (tx) => {
      const updated = await tx
        .update(serviceRequests)
        .set({
          status: to,
          ...(action === 'quote' && { quote: (dto.amount as number).toFixed(2) }),
          updatedAt: new Date(),
          updatedBy: actor.userId,
        })
        .where(and(eq(serviceRequests.id, requestId), eq(serviceRequests.status, t.from)))
        .returning({ id: serviceRequests.id });
      if (updated.length === 0) return false;
      await tx.insert(serviceRequestEvents).values({
        requestId,
        status: to,
        note: dto.note || null,
        actorProfileId: actor.profileId,
        createdBy: actor.userId,
        updatedBy: actor.userId,
      });
      return true;
    });
    if (!changed) throw new ConflictException('La solicitud cambió mientras la actualizabas. Vuelve a consultarla.');
    return this.get(actor, requestId);
  }

  /* ------------------------------ helpers ----------------------------- */

  /**
   * Carga la solicitud y determina el rol de quien consulta:
   *  - proveedor: el perfil ACTIVO es el dueño de la página;
   *  - cliente: el usuario es quien la creó.
   * Si no es ninguno, la solicitud "no existe" (no se revela que existe).
   */
  private async loadForActor(
    actor: Actor,
    requestId: number,
  ): Promise<{ req: ServiceRequest; page: ServicePage; role: RequestRole }> {
    const [row] = await this.db
      .select({ req: serviceRequests, page: servicePages })
      .from(serviceRequests)
      .innerJoin(servicePages, eq(servicePages.id, serviceRequests.pageId))
      .where(eq(serviceRequests.id, requestId))
      .limit(1);
    if (!row) throw new NotFoundException('La solicitud no existe.');
    const role: RequestRole | null =
      row.page.providerProfileId === actor.profileId ? 'provider' : row.req.clientUserId === actor.userId ? 'client' : null;
    if (!role) throw new NotFoundException('La solicitud no existe.');
    return { ...row, role };
  }

  private resolveMode(page: ServicePage, requested: CreateRequestDto['mode']) {
    if (requested) {
      if (!page.modes.includes(requested)) throw new BadRequestException(`Esta página no ofrece la modalidad "${requested}".`);
      return requested;
    }
    if (page.modes.length === 1) return page.modes[0];
    throw new BadRequestException(`Elige una modalidad: ${page.modes.join(', ')}.`);
  }

  private resolveSchedule(flow: string, raw: string | undefined): Date | null {
    if (flow !== 'booking') {
      if (raw) throw new BadRequestException('scheduledAt solo aplica a servicios con cita.');
      return null;
    }
    if (!raw) throw new BadRequestException('Elige la fecha y hora de la cita (scheduledAt).');
    const date = new Date(raw);
    if (Number.isNaN(date.getTime()) || date.getTime() <= Date.now()) {
      throw new BadRequestException('La cita debe ser en una fecha y hora futuras.');
    }
    if (date.getTime() > Date.now() + MAX_SCHEDULE_AHEAD_MS) {
      throw new BadRequestException('La cita no puede ser a más de 400 días.');
    }
    return date;
  }

  private async list(where: SQL, q: ListQuery): Promise<RequestPage> {
    const base = (extra?: SQL) =>
      this.db
        .select({ req: serviceRequests })
        .from(serviceRequests)
        .innerJoin(servicePages, eq(servicePages.id, serviceRequests.pageId))
        .where(and(where, extra));

    const rows = await base(q.group ? inArray(serviceRequests.status, STATUS_GROUPS[q.group]) : undefined)
      .orderBy(desc(serviceRequests.createdAt), desc(serviceRequests.id))
      .limit(q.limit)
      .offset(q.offset);

    const byStatus = await this.db
      .select({ status: serviceRequests.status, n: sql<number>`count(*)`.mapWith(Number) })
      .from(serviceRequests)
      .innerJoin(servicePages, eq(servicePages.id, serviceRequests.pageId))
      .where(where)
      .groupBy(serviceRequests.status);
    const sum = (list: string[]) => byStatus.filter((s) => list.includes(s.status)).reduce((n, s) => n + s.n, 0);
    const counts: RequestCounts = {
      new: sum(STATUS_GROUPS.new),
      active: sum(ACTIVE_STATUSES),
      closed: sum(CLOSED_STATUSES),
    };

    const ids = rows.map((r) => r.req.id);
    const fileCounts = ids.length
      ? await this.db
          .select({ requestId: serviceRequestFiles.requestId, n: sql<number>`count(*)`.mapWith(Number) })
          .from(serviceRequestFiles)
          .where(inArray(serviceRequestFiles.requestId, ids))
          .groupBy(serviceRequestFiles.requestId)
      : [];

    return {
      items: rows.map((r) => this.toListItem(r.req, fileCounts.find((f) => f.requestId === r.req.id)?.n ?? 0)),
      counts,
      limit: q.limit,
      offset: q.offset,
    };
  }

  private toListItem(r: ServiceRequest, fileCount: number): RequestListItem {
    const quote = toNumber(r.quote);
    const estimate = toNumber(r.estimate);
    return {
      id: r.id,
      pageId: r.pageId,
      pageName: r.pageName,
      offeringId: r.offeringId,
      offeringName: r.offeringName,
      unit: r.unit,
      flow: r.flow,
      status: r.status,
      mode: r.mode,
      scheduledAt: r.scheduledAt?.toISOString() ?? null,
      estimate,
      quote,
      total: quote ?? estimate,
      clientName: r.clientName,
      fileCount,
      createdAt: r.createdAt.toISOString(),
      updatedAt: r.updatedAt.toISOString(),
    };
  }
}
