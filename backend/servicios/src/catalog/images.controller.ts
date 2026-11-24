import { Controller, Get, Param, Res, StreamableFile } from '@nestjs/common';
import type { Response } from 'express';
import { Public } from '../common/gateway-auth.guard.js';
import { PositiveIntPipe } from '../common/positive-int.pipe.js';
import { PagesService } from './pages.service.js';

/**
 * Logo y portada de las páginas de servicios. PÚBLICO (debe coincidir con la ruta pública
 * `/service-images` del gateway): se muestran en el feed y en la vitrina sin token. Solo
 * lectura; subir o quitar una imagen se hace con PATCH /service-pages/:id (protegido).
 */
@Controller('service-images')
export class ImagesController {
  constructor(private readonly pages: PagesService) {}

  @Public()
  @Get(':id')
  async get(
    @Param('id', PositiveIntPipe) id: number,
    @Res({ passthrough: true }) res: Response,
  ): Promise<StreamableFile> {
    const image = await this.pages.getImage(id);
    res.set({
      'Content-Type': image.mimeType,
      'Content-Length': String(image.sizeBytes),
      // Cada imagen nueva tiene un id nuevo, así que el contenido de un id nunca cambia.
      'Cache-Control': 'public, max-age=31536000, immutable',
      ETag: `"${image.sha256}"`,
      'X-Content-Type-Options': 'nosniff',
      'Content-Security-Policy': "default-src 'none'; sandbox",
    });
    return new StreamableFile(image.data);
  }
}
