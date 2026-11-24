import {
  type ArgumentsHost,
  Catch,
  type ExceptionFilter,
  HttpException,
  HttpStatus,
  Logger,
} from '@nestjs/common';
import type { Request, Response } from 'express';

/** Error de Postgres (puede venir envuelto en `cause` por Drizzle). */
interface PgError {
  code?: string;
  constraint?: string;
}

function pgErrorOf(err: unknown): PgError | null {
  let cur: unknown = err;
  for (let i = 0; i < 4 && cur && typeof cur === 'object'; i++) {
    const code = (cur as PgError).code;
    if (typeof code === 'string' && /^[0-9A-Z]{5}$/.test(code)) return cur as PgError;
    cur = (cur as { cause?: unknown }).cause;
  }
  return null;
}

/** Traduce errores de base de datos a respuestas HTTP sin filtrar detalles internos. */
function mapDatabaseError(err: PgError): { status: number; message: string } {
  switch (err.code) {
    case '23505':
      return { status: HttpStatus.CONFLICT, message: 'El registro ya existe.' };
    case '23503':
      return { status: HttpStatus.CONFLICT, message: 'La operación referencia o depende de otro registro.' };
    case '23514':
    case '23502':
    case '22001':
    case '22P02':
    case '22003':
      return { status: HttpStatus.BAD_REQUEST, message: 'Los datos enviados no son válidos.' };
    default:
      return { status: HttpStatus.INTERNAL_SERVER_ERROR, message: 'Internal server error' };
  }
}

/**
 * Filtro catch-all con un único formato de error JSON:
 *  - HttpException: conserva status y mensaje.
 *  - Error de Postgres: se mapea a 409 / 400.
 *  - Cualquier otra cosa: 500 genérico (sin stack trace al cliente).
 */
@Catch()
export class AllExceptionsFilter implements ExceptionFilter {
  private readonly logger = new Logger('ExceptionFilter');

  catch(exception: unknown, host: ArgumentsHost): void {
    const ctx = host.switchToHttp();
    const response = ctx.getResponse<Response>();
    const request = ctx.getRequest<Request>();

    let status: number;
    let body: Record<string, unknown>;

    if (exception instanceof HttpException) {
      status = exception.getStatus();
      const raw = exception.getResponse();
      body = typeof raw === 'object' && raw !== null ? { ...(raw as Record<string, unknown>) } : { message: raw };
    } else {
      const pg = pgErrorOf(exception);
      const mapped = pg
        ? mapDatabaseError(pg)
        : { status: HttpStatus.INTERNAL_SERVER_ERROR, message: 'Internal server error' };
      status = mapped.status;
      body = { message: mapped.message };
    }

    if (status >= HttpStatus.INTERNAL_SERVER_ERROR) {
      const corr = request.headers['x-correlation-id'];
      this.logger.error(
        `[${Array.isArray(corr) ? corr[0] : (corr ?? '-')}] ${request.method} ${request.url} -> ${status}`,
        exception instanceof Error ? exception.stack : String(exception),
      );
    }

    response.status(status).json({
      statusCode: status,
      ...body,
      path: request.url,
      timestamp: new Date().toISOString(),
    });
  }
}
