import { Body, Controller, Delete, Get, HttpCode, Param, Patch, Post } from '@nestjs/common';
import { type Actor, CurrentActor } from '../common/actor.js';
import { RequireProfileType } from '../common/gateway-auth.guard.js';
import { PositiveIntPipe } from '../common/positive-int.pipe.js';
import { CreateOfferingDto, UpdateOfferingDto } from './dto/offering.dto.js';
import { OfferingsService } from './offerings.service.js';
import type { OfferingView } from './views.js';

/** Servicios de una página (con su formulario de solicitud). */
@Controller('service-pages/:pageId/offerings')
export class OfferingsController {
  constructor(private readonly offerings: OfferingsService) {}

  /** Crea un servicio con su formulario. Con `status: "published"` queda visible y se anuncia en el feed. */
  @RequireProfileType('service_provider')
  @Post()
  create(
    @CurrentActor() actor: Actor,
    @Param('pageId', PositiveIntPipe) pageId: number,
    @Body() dto: CreateOfferingDto,
  ): Promise<OfferingView> {
    return this.offerings.create(actor, pageId, dto);
  }

  /** Detalle de un servicio con su formulario. Un borrador solo lo ve el dueño. */
  @Get(':offeringId')
  get(
    @CurrentActor() actor: Actor,
    @Param('pageId', PositiveIntPipe) pageId: number,
    @Param('offeringId', PositiveIntPipe) offeringId: number,
  ): Promise<OfferingView> {
    return this.offerings.get(actor, pageId, offeringId);
  }

  /** Edita el servicio. Si se envía `fields`, reemplaza el formulario completo conservando los ids existentes. */
  @RequireProfileType('service_provider')
  @Patch(':offeringId')
  update(
    @CurrentActor() actor: Actor,
    @Param('pageId', PositiveIntPipe) pageId: number,
    @Param('offeringId', PositiveIntPipe) offeringId: number,
    @Body() dto: UpdateOfferingDto,
  ): Promise<OfferingView> {
    return this.offerings.update(actor, pageId, offeringId, dto);
  }

  /** Borrado lógico: las solicitudes ya recibidas se conservan. */
  @RequireProfileType('service_provider')
  @Delete(':offeringId')
  @HttpCode(204)
  async remove(
    @CurrentActor() actor: Actor,
    @Param('pageId', PositiveIntPipe) pageId: number,
    @Param('offeringId', PositiveIntPipe) offeringId: number,
  ): Promise<void> {
    await this.offerings.remove(actor, pageId, offeringId);
  }
}
