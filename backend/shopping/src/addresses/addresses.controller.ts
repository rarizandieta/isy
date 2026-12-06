import { Body, Controller, Delete, Get, HttpCode, Param, Patch, Post } from '@nestjs/common';
import { type Actor, CurrentActor } from '../common/actor.js';
import { RequireProfileType } from '../common/gateway-auth.guard.js';
import { PositiveIntPipe } from '../common/positive-int.pipe.js';
import { AddressesService } from './addresses.service.js';
import { CreateAddressDto, UpdateAddressDto } from './dto/address.dto.js';
import type { AddressView } from './views.js';

/**
 * Direcciones de entrega del comprador. Ruta PROTEGIDA en el gateway; exige el perfil
 * comprador activo y solo opera sobre las direcciones del usuario.
 */
@RequireProfileType('buyer')
@Controller('addresses')
export class AddressesController {
  constructor(private readonly addresses: AddressesService) {}

  @Get()
  list(@CurrentActor() actor: Actor): Promise<AddressView[]> {
    return this.addresses.list(actor);
  }

  @Post()
  create(@CurrentActor() actor: Actor, @Body() dto: CreateAddressDto): Promise<AddressView> {
    return this.addresses.create(actor, dto);
  }

  @Get(':id')
  get(@CurrentActor() actor: Actor, @Param('id', PositiveIntPipe) id: number): Promise<AddressView> {
    return this.addresses.get(actor, id);
  }

  @Patch(':id')
  update(
    @CurrentActor() actor: Actor,
    @Param('id', PositiveIntPipe) id: number,
    @Body() dto: UpdateAddressDto,
  ): Promise<AddressView> {
    return this.addresses.update(actor, id, dto);
  }

  @Post(':id/default')
  @HttpCode(200)
  setDefault(@CurrentActor() actor: Actor, @Param('id', PositiveIntPipe) id: number): Promise<AddressView> {
    return this.addresses.setDefault(actor, id);
  }

  @Delete(':id')
  @HttpCode(204)
  async remove(@CurrentActor() actor: Actor, @Param('id', PositiveIntPipe) id: number): Promise<void> {
    await this.addresses.remove(actor, id);
  }
}
