import { Transform } from 'class-transformer';
import {
  IsBoolean,
  IsIn,
  IsNumber,
  IsOptional,
  IsString,
  Matches,
  Max,
  MaxLength,
  Min,
  MinLength,
} from 'class-validator';
import { addressType } from '../../database/schema.js';
import type { AddressType } from '../../database/schema.js';

const trim = ({ value }: { value: unknown }) => (typeof value === 'string' ? value.trim() : value);
const PHONE = /^[0-9+()\-\s]{6,30}$/;

/** Cuerpo de POST /addresses. */
export class CreateAddressDto {
  @Transform(trim)
  @IsString()
  @MinLength(1)
  @MaxLength(80)
  label!: string;

  @IsOptional()
  @IsIn(addressType.enumValues)
  addressType?: AddressType;

  @Transform(trim)
  @IsString()
  @MinLength(1)
  @MaxLength(120)
  contactName!: string;

  @IsOptional()
  @Transform(trim)
  @Matches(PHONE, { message: 'phone debe tener entre 6 y 30 dígitos (se permiten +, (), - y espacios)' })
  phone?: string;

  @IsOptional()
  @Transform(trim)
  @IsString()
  @MinLength(1)
  @MaxLength(80)
  country?: string;

  @IsOptional()
  @Transform(trim)
  @IsString()
  @MaxLength(80)
  state?: string;

  @IsOptional()
  @Transform(trim)
  @IsString()
  @MaxLength(80)
  city?: string;

  @IsOptional()
  @Transform(trim)
  @IsString()
  @MaxLength(120)
  zone?: string;

  @Transform(trim)
  @IsString()
  @MinLength(1)
  @MaxLength(250)
  addressLine1!: string;

  @IsOptional()
  @Transform(trim)
  @IsString()
  @MaxLength(250)
  addressLine2?: string;

  @IsOptional()
  @Transform(trim)
  @IsString()
  @MaxLength(300)
  reference?: string;

  /** Coordenadas del pin en el mapa (las dos o ninguna). */
  @IsOptional()
  @IsNumber({ maxDecimalPlaces: 7 })
  @Min(-90)
  @Max(90)
  latitude?: number;

  @IsOptional()
  @IsNumber({ maxDecimalPlaces: 7 })
  @Min(-180)
  @Max(180)
  longitude?: number;

  @IsOptional()
  @IsBoolean()
  isDefault?: boolean;
}

/** Cuerpo de PATCH /addresses/:id. Todo opcional; `null` en los opcionales los borra. */
export class UpdateAddressDto {
  @IsOptional()
  @Transform(trim)
  @IsString()
  @MinLength(1)
  @MaxLength(80)
  label?: string;

  @IsOptional()
  @IsIn(addressType.enumValues)
  addressType?: AddressType;

  @IsOptional()
  @Transform(trim)
  @IsString()
  @MinLength(1)
  @MaxLength(120)
  contactName?: string;

  @IsOptional()
  @Transform(trim)
  @Matches(PHONE, { message: 'phone debe tener entre 6 y 30 dígitos (se permiten +, (), - y espacios)' })
  phone?: string | null;

  @IsOptional()
  @Transform(trim)
  @IsString()
  @MinLength(1)
  @MaxLength(80)
  country?: string;

  @IsOptional()
  @Transform(trim)
  @IsString()
  @MaxLength(80)
  state?: string | null;

  @IsOptional()
  @Transform(trim)
  @IsString()
  @MaxLength(80)
  city?: string | null;

  @IsOptional()
  @Transform(trim)
  @IsString()
  @MaxLength(120)
  zone?: string | null;

  @IsOptional()
  @Transform(trim)
  @IsString()
  @MinLength(1)
  @MaxLength(250)
  addressLine1?: string;

  @IsOptional()
  @Transform(trim)
  @IsString()
  @MaxLength(250)
  addressLine2?: string | null;

  @IsOptional()
  @Transform(trim)
  @IsString()
  @MaxLength(300)
  reference?: string | null;

  @IsOptional()
  @IsNumber({ maxDecimalPlaces: 7 })
  @Min(-90)
  @Max(90)
  latitude?: number | null;

  @IsOptional()
  @IsNumber({ maxDecimalPlaces: 7 })
  @Min(-180)
  @Max(180)
  longitude?: number | null;

  @IsOptional()
  @IsBoolean()
  isDefault?: boolean;
}
