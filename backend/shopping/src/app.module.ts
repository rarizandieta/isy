import { Module } from '@nestjs/common';
import { ConfigModule, ConfigService } from '@nestjs/config';
import { TypeOrmModule } from '@nestjs/typeorm';
import { HealthController } from './health.controller.js';
import { BuyerAddressEntity } from './modules/shopping/infrastructure/entities/buyer-address.entity.js';
import { CartEntity } from './modules/shopping/infrastructure/entities/cart.entity.js';
import { CartItemEntity } from './modules/shopping/infrastructure/entities/cart-item.entity.js';
import { OrderEntity } from './modules/shopping/infrastructure/entities/order.entity.js';
import { OrderItemEntity } from './modules/shopping/infrastructure/entities/order-item.entity.js';
import { OrderPaymentEntity } from './modules/shopping/infrastructure/entities/order-payment.entity.js';
import { OrderStatusHistoryEntity } from './modules/shopping/infrastructure/entities/order-status-history.entity.js';
import { AuditLogEntity } from './modules/shopping/infrastructure/entities/audit-log.entity.js';
import { ShoppingModule } from './modules/shopping/shopping.module.js';

@Module({
  imports: [
    ConfigModule.forRoot({
      isGlobal: true,
      envFilePath: [
        `.env.${process.env.NODE_ENV ?? 'development'}`,
        '.env',
      ],
    }),
    TypeOrmModule.forRootAsync({
      name: 'shopping',
      inject: [ConfigService],
      useFactory: (configService: ConfigService) => ({
        type: 'postgres',
        url: configService.getOrThrow<string>('DATABASE_URL'),
        entities: [
          BuyerAddressEntity,
          CartEntity,
          CartItemEntity,
          OrderEntity,
          OrderItemEntity,
          OrderPaymentEntity,
          OrderStatusHistoryEntity,
          AuditLogEntity,
        ],
        synchronize: false,
      }),
    }),
    ShoppingModule,
  ],
  controllers: [HealthController],
})
export class AppModule {}
