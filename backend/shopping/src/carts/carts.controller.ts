import { Body, Controller, Delete, Get, HttpCode, Param, Patch, Post } from '@nestjs/common';
import { type Actor, CurrentActor } from '../common/actor.js';
import { RequireProfileType } from '../common/gateway-auth.guard.js';
import { PositiveIntPipe } from '../common/positive-int.pipe.js';
import { CartsService } from './carts.service.js';
import { AddCartItemDto, UpdateCartItemDto } from './dto/cart.dto.js';
import type { CartView } from './views.js';

/**
 * Carritos del comprador (uno por tienda). Ruta PROTEGIDA en el gateway; exige el
 * perfil comprador activo y solo opera sobre los carritos del usuario.
 */
@RequireProfileType('buyer')
@Controller('carts')
export class CartsController {
  constructor(private readonly carts: CartsService) {}

  /** Carritos activos con sus productos y subtotal. */
  @Get()
  list(@CurrentActor() actor: Actor): Promise<CartView[]> {
    return this.carts.listActive(actor);
  }

  /** Agrega un producto (crea el carrito de esa tienda si no existe). Devuelve el carrito. */
  @Post('items')
  addItem(@CurrentActor() actor: Actor, @Body() dto: AddCartItemDto): Promise<CartView> {
    return this.carts.addItem(actor, dto);
  }

  @Get(':cartId')
  get(@CurrentActor() actor: Actor, @Param('cartId', PositiveIntPipe) cartId: number): Promise<CartView> {
    return this.carts.get(actor, cartId);
  }

  @Patch(':cartId/items/:itemId')
  updateItem(
    @CurrentActor() actor: Actor,
    @Param('cartId', PositiveIntPipe) cartId: number,
    @Param('itemId', PositiveIntPipe) itemId: number,
    @Body() dto: UpdateCartItemDto,
  ): Promise<CartView> {
    return this.carts.updateItem(actor, cartId, itemId, dto.quantity);
  }

  /** Quita un producto. Si era el último, el carrito se elimina. */
  @Delete(':cartId/items/:itemId')
  @HttpCode(204)
  async removeItem(
    @CurrentActor() actor: Actor,
    @Param('cartId', PositiveIntPipe) cartId: number,
    @Param('itemId', PositiveIntPipe) itemId: number,
  ): Promise<void> {
    await this.carts.removeItem(actor, cartId, itemId);
  }

  @Delete(':cartId')
  @HttpCode(204)
  async remove(@CurrentActor() actor: Actor, @Param('cartId', PositiveIntPipe) cartId: number): Promise<void> {
    await this.carts.remove(actor, cartId);
  }
}
