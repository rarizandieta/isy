import { IsInt, Max, Min } from 'class-validator';

export const MAX_QUANTITY = 999;
export const MAX_ITEMS_PER_CART = 50;

/**
 * Cuerpo de POST /carts/items. Solo QUÉ y CUÁNTO: el precio, nombre e imagen los
 * consulta el servidor a ministores (la app no puede fijar precios).
 */
export class AddCartItemDto {
  @IsInt()
  @Min(1)
  @Max(2_147_483_647)
  storeId!: number;

  @IsInt()
  @Min(1)
  @Max(2_147_483_647)
  productId!: number;

  @IsInt()
  @Min(1)
  @Max(MAX_QUANTITY)
  quantity!: number;
}

/** Cuerpo de PATCH /carts/:cartId/items/:itemId (cantidad final, no un delta). */
export class UpdateCartItemDto {
  @IsInt()
  @Min(1)
  @Max(MAX_QUANTITY)
  quantity!: number;
}
