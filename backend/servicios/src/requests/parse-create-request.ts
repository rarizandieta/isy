import { BadRequestException } from '@nestjs/common';
import { plainToInstance } from 'class-transformer';
import { type ValidationError, validate } from 'class-validator';
import { CreateRequestDto } from './dto/request.dto.js';

const isRecord = (v: unknown): v is Record<string, unknown> => typeof v === 'object' && v !== null && !Array.isArray(v);

function flatten(errors: ValidationError[], path = ''): string[] {
  return errors.flatMap((e) => {
    const here = path ? `${path}.${e.property}` : e.property;
    const own = Object.values(e.constraints ?? {}).map((m) => `${here}: ${m}`);
    return [...own, ...flatten(e.children ?? [], here)];
  });
}

/**
 * La solicitud llega de dos maneras:
 *  - JSON puro (sin archivos): el cuerpo ES el payload.
 *  - multipart/form-data (con archivos): el payload viaja como JSON en la parte `payload` y
 *    cada archivo en una parte llamada como el id del campo (p. ej. "12").
 * Como el ValidationPipe global no sabe de esa doble forma, se valida aquí con las mismas
 * reglas (whitelist estricta).
 */
export async function parseCreateRequest(body: unknown): Promise<CreateRequestDto> {
  let raw: unknown = body;
  if (isRecord(body) && typeof body.payload === 'string') {
    try {
      raw = JSON.parse(body.payload);
    } catch {
      throw new BadRequestException('La parte "payload" no es JSON válido.');
    }
  }
  if (!isRecord(raw)) throw new BadRequestException('El cuerpo de la solicitud no es válido.');

  const dto = plainToInstance(CreateRequestDto, raw);
  const errors = await validate(dto, { whitelist: true, forbidNonWhitelisted: true });
  if (errors.length > 0) {
    throw new BadRequestException({ message: flatten(errors), error: 'Bad Request' });
  }
  return dto;
}
