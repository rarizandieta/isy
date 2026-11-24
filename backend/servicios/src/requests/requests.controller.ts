import {
  BadRequestException,
  Body,
  Controller,
  Get,
  HttpCode,
  Param,
  Post,
  Query,
  Res,
  StreamableFile,
  UploadedFiles,
  UseInterceptors,
} from '@nestjs/common';
import { AnyFilesInterceptor } from '@nestjs/platform-express';
import type { Response } from 'express';
import { type Actor, CurrentActor } from '../common/actor.js';
import { RequireProfileType } from '../common/gateway-auth.guard.js';
import { PositiveIntPipe } from '../common/positive-int.pipe.js';
import { uploadLimits } from '../config/env.validation.js';
import { contentDisposition, isInlineSafe } from '../domain/attachments.js';
import { REQUEST_ACTIONS, type RequestAction } from '../domain/request-state.js';
import { ActionDto } from './dto/request.dto.js';
import { ListQueryDto } from './dto/list-query.dto.js';
import { parseCreateRequest } from './parse-create-request.js';
import { RequestsService } from './requests.service.js';
import type { RequestDetail, RequestPage } from './views.js';

/**
 * Límites de subida (multer, en memoria). Se leen de process.env al cargar el módulo porque
 * el interceptor se declara con un decorador. `fileSize` corta la subida apenas un archivo
 * lo excede; el total por solicitud se valida en el servicio.
 */
const LIMITS = uploadLimits();
const UPLOAD_OPTIONS = {
  limits: {
    fileSize: LIMITS.maxFileBytes,
    files: LIMITS.maxFiles,
    fields: 10,
    fieldSize: 512 * 1024, // la parte "payload" (JSON)
    parts: LIMITS.maxFiles + 10,
  },
};

/**
 * Solicitudes de servicio. Todas las rutas son PROTEGIDAS en el gateway. Los adjuntos son
 * privados: solo el cliente y el proveedor de esa solicitud pueden descargarlos.
 */
@Controller('service-requests')
export class RequestsController {
  constructor(private readonly requests: RequestsService) {}

  /**
   * Envía una solicitud. Dos formas de enviarla:
   *  - `application/json`: el cuerpo es el payload (sin archivos).
   *  - `multipart/form-data`: parte `payload` (JSON) + una parte por archivo, llamada como el
   *    id del campo de archivos del formulario (p. ej. `12`).
   */
  @Post()
  @UseInterceptors(AnyFilesInterceptor(UPLOAD_OPTIONS))
  async create(
    @CurrentActor() actor: Actor,
    @Body() body: unknown,
    @UploadedFiles() files: Express.Multer.File[] | undefined,
  ): Promise<RequestDetail> {
    const dto = await parseCreateRequest(body);
    return this.requests.create(actor, dto, files ?? []);
  }

  /** Mis solicitudes como cliente. */
  @Get('mine')
  mine(@CurrentActor() actor: Actor, @Query() q: ListQueryDto): Promise<RequestPage> {
    return this.requests.mine(actor, { group: q.group, limit: q.limit ?? 30, offset: q.offset ?? 0 });
  }

  /** Bandeja del proveedor: solicitudes recibidas por las páginas del perfil activo. */
  @RequireProfileType('service_provider')
  @Get('received')
  received(@CurrentActor() actor: Actor, @Query() q: ListQueryDto): Promise<RequestPage> {
    return this.requests.received(actor, {
      group: q.group,
      pageId: q.pageId,
      limit: q.limit ?? 30,
      offset: q.offset ?? 0,
    });
  }

  @Get(':id')
  get(@CurrentActor() actor: Actor, @Param('id', PositiveIntPipe) id: number): Promise<RequestDetail> {
    return this.requests.get(actor, id);
  }

  /**
   * Acciones del ciclo de vida: quote, accept, reject, start, ready, complete, cancel.
   * Qué rol puede ejecutar cuál (y en qué estado) lo decide la máquina de estados; el detalle
   * de la solicitud trae `allowedActions`.
   */
  @Post(':id/actions/:action')
  @HttpCode(200)
  act(
    @CurrentActor() actor: Actor,
    @Param('id', PositiveIntPipe) id: number,
    @Param('action') action: string,
    @Body() dto: ActionDto,
  ): Promise<RequestDetail> {
    if (!(REQUEST_ACTIONS as readonly string[]).includes(action)) {
      throw new BadRequestException(`Acción desconocida "${action}". Válidas: ${REQUEST_ACTIONS.join(', ')}.`);
    }
    return this.requests.act(actor, id, action as RequestAction, dto);
  }

  /** Descarga un adjunto (`?inline=1` solo lo muestra en línea si es una imagen de formato seguro). */
  @Get(':id/files/:fileId')
  async download(
    @CurrentActor() actor: Actor,
    @Param('id', PositiveIntPipe) id: number,
    @Param('fileId', PositiveIntPipe) fileId: number,
    @Query('inline') inline: string | undefined,
    @Res({ passthrough: true }) res: Response,
  ): Promise<StreamableFile> {
    const file = await this.requests.getFile(actor, id, fileId);
    const showInline = inline === '1' && isInlineSafe(file.mimeType);
    res.set({
      'Content-Type': file.mimeType,
      'Content-Disposition': contentDisposition(file.fileName, showInline),
      'Content-Length': String(file.sizeBytes),
      // El archivo lo subió un tercero: que el navegador no lo reinterprete ni ejecute nada.
      'X-Content-Type-Options': 'nosniff',
      'Content-Security-Policy': "default-src 'none'; sandbox",
      'Cache-Control': 'private, no-store',
    });
    return new StreamableFile(file.data);
  }
}
