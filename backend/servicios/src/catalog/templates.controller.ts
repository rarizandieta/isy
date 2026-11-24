import { Controller, Get } from '@nestjs/common';
import { SERVICE_CATEGORIES, SERVICE_TEMPLATES, SERVICE_UNITS } from './service-templates.js';

/** Catálogo de arranque para el editor: plantillas, categorías y unidades sugeridas. */
@Controller('service-templates')
export class TemplatesController {
  @Get()
  list() {
    return {
      templates: SERVICE_TEMPLATES,
      categories: SERVICE_CATEGORIES,
      units: SERVICE_UNITS,
    };
  }
}
