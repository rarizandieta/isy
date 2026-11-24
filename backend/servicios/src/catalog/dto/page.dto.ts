import { Transform } from 'class-transformer';
import {
  ArrayMinSize,
  ArrayUnique,
  IsArray,
  IsBoolean,
  IsIn,
  IsOptional,
  IsString,
  Matches,
  MaxLength,
  MinLength,
} from 'class-validator';
import { paymentMethod, serviceMode } from '../../database/schema.js';
import { MAX_PAGE_IMAGE_BASE64_CHARS } from '../../domain/images.js';
import type { PaymentMethod, ServiceMode } from '../../database/schema.js';

const HEX_COLOR = /^#[0-9A-Fa-f]{6}$/;
const trim = ({ value }: { value: unknown }) => (typeof value === 'string' ? value.trim() : value);

/** Cuerpo de POST /service-pages. */
export class CreatePageDto {
  @Transform(trim)
  @IsString()
  @MinLength(1)
  @MaxLength(80)
  name!: string;

  @IsOptional()
  @Transform(trim)
  @IsString()
  @MaxLength(120)
  tagline?: string;

  @IsOptional()
  @Transform(trim)
  @IsString()
  @MaxLength(4000)
  description?: string;

  /** Texto libre; "Otro" sirve para giros no previstos. Por defecto, el de la plantilla. */
  @IsOptional()
  @Transform(trim)
  @IsString()
  @MinLength(1)
  @MaxLength(60)
  category?: string;

  @IsOptional()
  @Matches(HEX_COLOR, { message: 'accentColor debe ser un color hex #RRGGBB' })
  accentColor?: string;

  @IsOptional()
  @IsBoolean()
  isAvailable?: boolean;

  @IsOptional()
  @Transform(trim)
  @IsString()
  @MaxLength(120)
  schedule?: string;

  @IsOptional()
  @Transform(trim)
  @IsString()
  @MaxLength(120)
  zone?: string;

  @IsOptional()
  @IsArray()
  @ArrayMinSize(1)
  @ArrayUnique()
  @IsIn(serviceMode.enumValues, { each: true })
  modes?: ServiceMode[];

  @IsOptional()
  @IsArray()
  @ArrayMinSize(1)
  @ArrayUnique()
  @IsIn(paymentMethod.enumValues, { each: true })
  paymentMethods?: PaymentMethod[];

  /**
   * Logo / portada como data URI base64 (JPG, PNG o WebP, máx. 3 MB), igual que en las Mini
   * Tiendas. En PATCH: ausente = sin cambios; 
ull o '' = quitar la imagen.
   */
  @IsOptional()
  @IsString()
  @MaxLength(MAX_PAGE_IMAGE_BASE64_CHARS)
  logoImageBase64?: string | null;

  @IsOptional()
  @IsString()
  @MaxLength(MAX_PAGE_IMAGE_BASE64_CHARS)
  coverImageBase64?: string | null;

  /** Plantilla de arranque: precarga categoría, modalidades, color y servicios de ejemplo (borrador). */
  @IsOptional()
  @IsString()
  @MaxLength(30)
  templateId?: string;
}

/**
 * Cuerpo de PATCH /service-pages/:id. Todo opcional. Enviar `null` en tagline,
 * description, schedule o zone los borra.
 */
export class UpdatePageDto {
  @IsOptional()
  @Transform(trim)
  @IsString()
  @MinLength(1)
  @MaxLength(80)
  name?: string;

  @IsOptional()
  @Transform(trim)
  @IsString()
  @MaxLength(120)
  tagline?: string | null;

  @IsOptional()
  @Transform(trim)
  @IsString()
  @MaxLength(4000)
  description?: string | null;

  @IsOptional()
  @Transform(trim)
  @IsString()
  @MinLength(1)
  @MaxLength(60)
  category?: string;

  @IsOptional()
  @Matches(HEX_COLOR, { message: 'accentColor debe ser un color hex #RRGGBB' })
  accentColor?: string;

  @IsOptional()
  @IsBoolean()
  isAvailable?: boolean;

  @IsOptional()
  @Transform(trim)
  @IsString()
  @MaxLength(120)
  schedule?: string | null;

  @IsOptional()
  @Transform(trim)
  @IsString()
  @MaxLength(120)
  zone?: string | null;

  @IsOptional()
  @IsArray()
  @ArrayMinSize(1)
  @ArrayUnique()
  @IsIn(serviceMode.enumValues, { each: true })
  modes?: ServiceMode[];

  @IsOptional()
  @IsArray()
  @ArrayMinSize(1)
  @ArrayUnique()
  @IsIn(paymentMethod.enumValues, { each: true })
  paymentMethods?: PaymentMethod[];

  /**
   * Logo / portada como data URI base64 (JPG, PNG o WebP, máx. 3 MB), igual que en las Mini
   * Tiendas. En PATCH: ausente = sin cambios; 
ull o '' = quitar la imagen.
   */
  @IsOptional()
  @IsString()
  @MaxLength(MAX_PAGE_IMAGE_BASE64_CHARS)
  logoImageBase64?: string | null;

  @IsOptional()
  @IsString()
  @MaxLength(MAX_PAGE_IMAGE_BASE64_CHARS)
  coverImageBase64?: string | null;
}
