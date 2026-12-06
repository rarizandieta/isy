import { Module } from '@nestjs/common';
import { AddressesController } from './addresses/addresses.controller.js';
import { AddressesService } from './addresses/addresses.service.js';
import { CartsController } from './carts/carts.controller.js';
import { CartsService } from './carts/carts.service.js';
import { MinistoresClient } from './catalog/ministores.client.js';
import { OrdersController } from './orders/orders.controller.js';
import { OrdersService } from './orders/orders.service.js';

/** Compras: direcciones del comprador, carritos por tienda y pedidos. */
@Module({
  controllers: [AddressesController, CartsController, OrdersController],
  providers: [MinistoresClient, AddressesService, CartsService, OrdersService],
})
export class ShoppingModule {}
