import { BadRequestException, Body, Controller, Get, Headers, HttpCode, Param, Post, Query } from '@nestjs/common';
import { type Actor, CurrentActor } from '../common/actor.js';
import { RequireProfileType } from '../common/gateway-auth.guard.js';
import { PositiveIntPipe } from '../common/positive-int.pipe.js';
import { ORDER_ACTIONS, type OrderAction } from '../domain/order-state.js';
import { CheckoutDto, ListOrdersQueryDto, OrderActionDto } from './dto/order.dto.js';
import { OrdersService } from './orders.service.js';
import type { OrderDetail, OrderPage } from './views.js';

/**
 * Pedidos. Rutas PROTEGIDAS en el gateway. El comprador paga y consulta los suyos; el
 * vendedor atiende los de su tienda. El detalle trae `role` y `allowedActions`.
 */
@Controller('orders')
export class OrdersController {
  constructor(private readonly orders: OrdersService) {}

  /** Checkout de un carrito. Cabecera opcional `Idempotency-Key` para reintentos seguros. */
  @RequireProfileType('buyer')
  @Post()
  checkout(
    @CurrentActor() actor: Actor,
    @Body() dto: CheckoutDto,
    @Headers('idempotency-key') idempotencyKey: string | undefined,
  ): Promise<OrderDetail> {
    return this.orders.checkout(actor, dto, idempotencyKey);
  }

  /** Mis pedidos como comprador (`?group=active|completed|cancelled`). */
  @RequireProfileType('buyer')
  @Get('mine')
  mine(@CurrentActor() actor: Actor, @Query() q: ListOrdersQueryDto): Promise<OrderPage> {
    return this.orders.mine(actor, q.group, q.limit ?? 20, q.offset ?? 0);
  }

  /** Pedidos recibidos por la tienda del perfil vendedor activo. */
  @RequireProfileType('seller')
  @Get('received')
  received(@CurrentActor() actor: Actor, @Query() q: ListOrdersQueryDto): Promise<OrderPage> {
    return this.orders.received(actor, q.group, q.limit ?? 20, q.offset ?? 0);
  }

  @Get(':id')
  get(@CurrentActor() actor: Actor, @Param('id', PositiveIntPipe) id: number): Promise<OrderDetail> {
    return this.orders.get(actor, id);
  }

  /**
   * Acciones del ciclo de vida (pay, cancel, verify_payment, confirm, reject, prepare,
   * ready, dispatch, deliver). Qué rol puede cuál, y en qué estado, lo decide la máquina
   * de estados (domain/order-state.ts).
   */
  @Post(':id/actions/:action')
  @HttpCode(200)
  act(
    @CurrentActor() actor: Actor,
    @Param('id', PositiveIntPipe) id: number,
    @Param('action') action: string,
    @Body() dto: OrderActionDto,
  ): Promise<OrderDetail> {
    if (!(ORDER_ACTIONS as readonly string[]).includes(action)) {
      throw new BadRequestException(`Acción desconocida "${action}". Válidas: ${ORDER_ACTIONS.join(', ')}.`);
    }
    return this.orders.act(actor, id, action as OrderAction, dto);
  }
}
