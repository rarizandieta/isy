import { Module } from '@nestjs/common';
import { ImagesController } from './images.controller.js';
import { OfferingsController } from './offerings.controller.js';
import { OfferingsService } from './offerings.service.js';
import { PageAccess } from './page-access.service.js';
import { PagesController } from './pages.controller.js';
import { PagesService } from './pages.service.js';
import { TemplatesController } from './templates.controller.js';

/** Catálogo: páginas de servicios, servicios con su formulario y plantillas de arranque. */
@Module({
  controllers: [PagesController, OfferingsController, TemplatesController, ImagesController],
  providers: [PagesService, OfferingsService, PageAccess],
  exports: [PageAccess],
})
export class CatalogModule {}
