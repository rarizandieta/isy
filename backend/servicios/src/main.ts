import { Logger, ValidationPipe } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { NestFactory } from '@nestjs/core';
import type { NestExpressApplication } from '@nestjs/platform-express';
import { AppModule } from './app.module.js';
import { AllExceptionsFilter } from './common/all-exceptions.filter.js';
import { validateEnv } from './config/env.validation.js';
import { runMigrations } from './database/migrate.js';

async function bootstrap() {
  const logger = new Logger('Bootstrap');

  // 1) Entorno válido y base lista ANTES de aceptar tráfico: se crea la base si falta y se
  //    aplican las migraciones pendientes (así quien arranca el proyecto por primera vez, o con
  //    tablas nuevas, las obtiene solo). Si algo falla aquí, el servicio no arranca.
  const env = validateEnv(process.env);
  await runMigrations(env.DATABASE_URL);

  // 2) Aplicación.
  const app = await NestFactory.create<NestExpressApplication>(AppModule);
  app.disable('x-powered-by');
  // El logo y la portada viajan como base64 dentro del JSON de la página (hasta 3 MB c/u).
  app.useBodyParser('json', { limit: '12mb' });
  app.useGlobalPipes(
    new ValidationPipe({
      whitelist: true,
      forbidNonWhitelisted: true,
      transform: true,
    }),
  );
  app.useGlobalFilters(new AllExceptionsFilter());
  app.enableShutdownHooks();

  const config = app.get(ConfigService);
  const port = config.getOrThrow<number>('PORT');
  await app.listen(port);
  logger.log(`Servicio "servicios" escuchando en :${port}`);
}

await bootstrap();
