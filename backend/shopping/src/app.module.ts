import { Module } from '@nestjs/common';
import { ConfigModule } from '@nestjs/config';
import { APP_GUARD } from '@nestjs/core';
import { GatewayAuthGuard } from './common/gateway-auth.guard.js';
import { validateEnv } from './config/env.validation.js';
import { DatabaseModule } from './database/database.module.js';
import { HealthController } from './health.controller.js';
import { ShoppingModule } from './shopping.module.js';

@Module({
  imports: [ConfigModule.forRoot({ isGlobal: true, validate: validateEnv }), DatabaseModule, ShoppingModule],
  controllers: [HealthController],
  providers: [
    // Autorización por contexto del gateway en TODAS las rutas (salvo las marcadas @Public()).
    { provide: APP_GUARD, useClass: GatewayAuthGuard },
  ],
})
export class AppModule {}
