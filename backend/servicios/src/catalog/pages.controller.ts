import { Body, Controller, Delete, Get, HttpCode, Param, Patch, Post, Query } from '@nestjs/common';
import { type Actor, CurrentActor } from '../common/actor.js';
import { RequireProfileType } from '../common/gateway-auth.guard.js';
import { PositiveIntPipe } from '../common/positive-int.pipe.js';
import { CreatePageDto, UpdatePageDto } from './dto/page.dto.js';
import { PagesService } from './pages.service.js';
import type { PageView } from './views.js';

/**
 * Páginas de servicios. Todas las rutas son PROTEGIDAS en el gateway: llegan con
 * x-user-id / x-profile-id / x-profile-type ya validados. Administrar exige que el perfil
 * activo sea de servicios (`service_provider`) y dueño de la página.
 */
@Controller('service-pages')
export class PagesController {
  constructor(private readonly pages: PagesService) {}

  /** Crea una página de servicios para el perfil activo (opcionalmente desde una plantilla). */
  @RequireProfileType('service_provider')
  @Post()
  create(@CurrentActor() actor: Actor, @Body() dto: CreatePageDto): Promise<PageView> {
    return this.pages.create(actor, dto);
  }

  /** Páginas del perfil activo, con contadores de servicios y solicitudes nuevas. */
  @RequireProfileType('service_provider')
  @Get('mine')
  mine(@CurrentActor() actor: Actor): Promise<PageView[]> {
    return this.pages.listMine(actor);
  }

  /** Páginas de un perfil de servicios (`?providerProfileId=`), para ver los servicios de un proveedor. */
  @Get()
  byProvider(
    @CurrentActor() actor: Actor,
    @Query('providerProfileId', PositiveIntPipe) providerProfileId: number,
  ): Promise<PageView[]> {
    return this.pages.listByProvider(actor, providerProfileId);
  }

  /** Detalle de una página con sus servicios y formularios (los borradores, solo para el dueño). */
  @Get(':id')
  get(@CurrentActor() actor: Actor, @Param('id', PositiveIntPipe) id: number): Promise<PageView> {
    return this.pages.get(actor, id);
  }

  @RequireProfileType('service_provider')
  @Patch(':id')
  update(
    @CurrentActor() actor: Actor,
    @Param('id', PositiveIntPipe) id: number,
    @Body() dto: UpdatePageDto,
  ): Promise<PageView> {
    return this.pages.update(actor, id, dto);
  }

  /** Borrado lógico. 409 si hay solicitudes activas. */
  @RequireProfileType('service_provider')
  @Delete(':id')
  @HttpCode(204)
  async remove(@CurrentActor() actor: Actor, @Param('id', PositiveIntPipe) id: number): Promise<void> {
    await this.pages.remove(actor, id);
  }
}
