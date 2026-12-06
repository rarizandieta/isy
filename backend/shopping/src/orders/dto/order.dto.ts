import { Transform, Type } from 'class-transformer';
import { IsIn, IsInt, IsNumber, IsOptional, IsString, Max, MaxLength, Min, MinLength } from 'class-validator';
import { fulfillmentType, paymentMethod } from '../../database/schema.js';
import type { FulfillmentType, PaymentMethod } from '../../database/schema.js';
import { STATUS_GROUPS, type StatusGroup } from '../../domain/order-state.js';

const trim = ({ value }: { value: unknown }) => (typeof value === 'string' ? value.trim() : value);

/** Cuerpo de POST /orders (checkout de UN carrito = una tienda). */
export class CheckoutDto {
  @IsInt()
  @Min(1)
  @Max(2_147_483_647)
  cartId!: number;

  @IsIn(fulfillmentType.enumValues)
  fulfillmentType!: FulfillmentType;

  @IsIn(paymentMethod.enumValues)
  paymentMethod!: PaymentMethod;

  /** Obligatoria para entrega local o envío; se ignora al recoger en tienda. */
  @IsOptional()
  @IsInt()
  @Min(1)
  @Max(2_147_483_647)
  addressId?: number;

  @IsOptional()
  @Transform(trim)
  @IsString()
  @MaxLength(500)
  notes?: string;

  /** Número de transferencia / voucher, si ya pagó (no aplica a efectivo). */
  @IsOptional()
  @Transform(trim)
  @IsString()
  @MinLength(3)
  @MaxLength(120)
  paymentReference?: string;

  /**
   * Total que el comprador está viendo y acepta pagar. Si el servidor calcula otro
   * (cambió un precio o la tarifa), responde 409 y no crea el pedido.
   */
  @IsNumber({ maxDecimalPlaces: 2 })
  @Min(0)
  @Max(100_000_000)
  expectedTotal!: number;
}

/** Cuerpo de POST /orders/:id/actions/:action. */
export class OrderActionDto {
  /** Comentario para la línea de tiempo (obligatorio al rechazar o cuando el vendedor cancela). */
  @IsOptional()
  @Transform(trim)
  @IsString()
  @MaxLength(500)
  note?: string;

  /** Referencia del pago (obligatoria en `pay`). */
  @IsOptional()
  @Transform(trim)
  @IsString()
  @MinLength(3)
  @MaxLength(120)
  reference?: string;
}

/** Query de GET /orders/mine y /orders/received. */
export class ListOrdersQueryDto {
  @IsOptional()
  @IsIn(Object.keys(STATUS_GROUPS))
  group?: StatusGroup;

  @IsOptional()
  @Type(() => Number)
  @IsInt()
  @Min(1)
  @Max(50)
  limit?: number;

  @IsOptional()
  @Type(() => Number)
  @IsInt()
  @Min(0)
  @Max(10_000)
  offset?: number;
}
