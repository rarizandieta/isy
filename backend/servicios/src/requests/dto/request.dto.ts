import { Transform, Type } from 'class-transformer';
import {
  ArrayMaxSize,
  IsArray,
  IsIn,
  IsInt,
  IsISO8601,
  IsNumber,
  IsOptional,
  IsString,
  Max,
  MaxLength,
  Min,
  ValidateNested,
} from 'class-validator';
import { serviceMode } from '../../database/schema.js';
import type { ServiceMode } from '../../database/schema.js';
import { MAX_FIELDS_PER_OFFERING, MAX_OPTIONS_PER_FIELD } from '../../domain/form.js';

const trim = ({ value }: { value: unknown }) => (typeof value === 'string' ? value.trim() : value);

/** Respuesta a un campo del formulario. Los archivos NO van aquí: se suben como partes multipart. */
export class AnswerDto {
  @IsInt()
  @Min(1)
  @Max(2_147_483_647)
  fieldId!: number;

  /** text, long_text, address, number, choice, toggle ("true"/"false"), date (YYYY-MM-DD), time (HH:mm). */
  @IsOptional()
  @IsString()
  @MaxLength(4000)
  value?: string;

  /** multi_choice: las opciones elegidas. */
  @IsOptional()
  @IsArray()
  @ArrayMaxSize(MAX_OPTIONS_PER_FIELD)
  @IsString({ each: true })
  @MaxLength(200, { each: true })
  values?: string[];
}

/** Cuerpo de POST /service-requests (JSON, o el campo `payload` de un multipart). */
export class CreateRequestDto {
  @IsInt()
  @Min(1)
  @Max(2_147_483_647)
  offeringId!: number;

  /** Obligatoria si la página ofrece más de una modalidad. */
  @IsOptional()
  @IsIn(serviceMode.enumValues)
  mode?: ServiceMode;

  /** Fecha y hora preferidas. Obligatoria en servicios con cita; no aplica en los demás flujos. */
  @IsOptional()
  @IsISO8601({ strict: true })
  scheduledAt?: string;

  @IsOptional()
  @Transform(trim)
  @IsString()
  @MaxLength(2000)
  note?: string;

  /**
   * Cómo quiere aparecerle al proveedor. Solo informativo: la identidad real es el usuario
   * que viene del gateway, este texto lo manda el cliente.
   */
  @IsOptional()
  @Transform(trim)
  @IsString()
  @MaxLength(120)
  clientName?: string;

  @IsOptional()
  @IsArray()
  @ArrayMaxSize(MAX_FIELDS_PER_OFFERING)
  @ValidateNested({ each: true })
  @Type(() => AnswerDto)
  answers?: AnswerDto[];
}

/** Cuerpo de POST /service-requests/:id/actions/:action. */
export class ActionDto {
  /** Precio de la cotización. Obligatorio en `quote`. */
  @IsOptional()
  @IsNumber({ maxDecimalPlaces: 2 })
  @Min(0.01)
  @Max(10_000_000)
  amount?: number;

  @IsOptional()
  @Transform(trim)
  @IsString()
  @MaxLength(500)
  note?: string;
}
