import { Module } from '@nestjs/common';
import { RequestsController } from './requests.controller.js';
import { RequestsService } from './requests.service.js';

/** Solicitudes de servicio: envío con adjuntos, bandejas, ciclo de vida y descarga de archivos. */
@Module({
  controllers: [RequestsController],
  providers: [RequestsService],
})
export class RequestsModule {}
