import { Transform, Type } from 'class-transformer';
import {
  ArrayMaxSize,
  IsArray,
  IsBoolean,
  IsIn,
  IsInt,
  IsNumber,
  IsOptional,
  IsString,
  Max,
  MaxLength,
  Min,
  MinLength,
  ValidateNested,
} from 'class-validator';
import { fieldType, offeringStatus, pricingModel, serviceFlow } from '../../database/schema.js';
import type { FieldType, OfferingStatus, PricingModel, ServiceFlow } from '../../database/schema.js';
import { MAX_FIELDS_PER_OFFERING, MAX_OPTIONS_PER_FIELD } from '../../domain/form.js';

const trim = ({ value }: { value: unknown }) => (typeof value === 'string' ? value.trim() : value);

/** Opción de un campo de selección. `extra` es un costo adicional por unidad. */
export class FieldOptionDto {
  @Transform(trim)
  @IsString()
  @MinLength(1)
  @MaxLength(60)
  label!: string;

  @IsOptional()
  @IsNumber({ maxDecimalPlaces: 2 })
  @Min(0)
  @Max(100_000)
  extra?: number;
}

/**
 * Un campo del formulario de solicitud. Con `id` se actualiza el campo existente; sin
 * `id` se crea. Los campos que no vengan en la lista se eliminan.
 */
export class FieldDto {
  @IsOptional()
  @IsInt()
  @Min(1)
  @Max(2_147_483_647)
  id?: number;

  @Transform(trim)
  @IsString()
  @MinLength(1)
  @MaxLength(80)
  label!: string;

  @IsIn(fieldType.enumValues)
  type!: FieldType;

  @IsOptional()
  @IsBoolean()
  isRequired?: boolean;

  @IsOptional()
  @Transform(trim)
  @IsString()
  @MaxLength(120)
  hint?: string | null;

  /** Obligatorias (mínimo 2) en choice / multi_choice; no se admiten en otros tipos. */
  @IsOptional()
  @IsArray()
  @ArrayMaxSize(MAX_OPTIONS_PER_FIELD)
  @ValidateNested({ each: true })
  @Type(() => FieldOptionDto)
  options?: FieldOptionDto[];

  /** Solo un campo numérico por servicio: multiplica el estimado (p. ej. nº de copias). */
  @IsOptional()
  @IsBoolean()
  isQuantity?: boolean;
}

/** Cuerpo de POST /service-pages/:pageId/offerings. */
export class CreateOfferingDto {
  @Transform(trim)
  @IsString()
  @MinLength(1)
  @MaxLength(100)
  name!: string;

  @IsOptional()
  @Transform(trim)
  @IsString()
  @MaxLength(4000)
  description?: string;

  @IsOptional()
  @IsIn(serviceFlow.enumValues)
  flow?: ServiceFlow;

  @IsOptional()
  @IsIn(pricingModel.enumValues)
  pricing?: PricingModel;

  /** Obligatorio (> 0) si pricing es fixed, from o per_unit. */
  @IsOptional()
  @IsNumber({ maxDecimalPlaces: 2 })
  @Min(0.01)
  @Max(10_000_000)
  price?: number;

  @IsOptional()
  @Transform(trim)
  @IsString()
  @MinLength(1)
  @MaxLength(24)
  unit?: string;

  @IsOptional()
  @IsInt()
  @Min(1)
  @Max(1440)
  durationMinutes?: number;

  @IsOptional()
  @IsBoolean()
  isFeatured?: boolean;

  /** `published` lo hace visible y lo anuncia en el feed. Por defecto: draft. */
  @IsOptional()
  @IsIn(offeringStatus.enumValues)
  status?: OfferingStatus;

  @IsOptional()
  @IsArray()
  @ArrayMaxSize(MAX_FIELDS_PER_OFFERING)
  @ValidateNested({ each: true })
  @Type(() => FieldDto)
  fields?: FieldDto[];
}

/**
 * Cuerpo de PATCH /service-pages/:pageId/offerings/:id. Todo opcional.
 * Si se envía `fields`, REEMPLAZA el formulario completo (ver FieldDto).
 */
export class UpdateOfferingDto {
  @IsOptional()
  @Transform(trim)
  @IsString()
  @MinLength(1)
  @MaxLength(100)
  name?: string;

  @IsOptional()
  @Transform(trim)
  @IsString()
  @MaxLength(4000)
  description?: string | null;

  @IsOptional()
  @IsIn(serviceFlow.enumValues)
  flow?: ServiceFlow;

  @IsOptional()
  @IsIn(pricingModel.enumValues)
  pricing?: PricingModel;

  @IsOptional()
  @IsNumber({ maxDecimalPlaces: 2 })
  @Min(0.01)
  @Max(10_000_000)
  price?: number;

  @IsOptional()
  @Transform(trim)
  @IsString()
  @MinLength(1)
  @MaxLength(24)
  unit?: string;

  @IsOptional()
  @IsInt()
  @Min(1)
  @Max(1440)
  durationMinutes?: number | null;

  @IsOptional()
  @IsBoolean()
  isFeatured?: boolean;

  @IsOptional()
  @IsIn(offeringStatus.enumValues)
  status?: OfferingStatus;

  @IsOptional()
  @IsArray()
  @ArrayMaxSize(MAX_FIELDS_PER_OFFERING)
  @ValidateNested({ each: true })
  @Type(() => FieldDto)
  fields?: FieldDto[];
}
