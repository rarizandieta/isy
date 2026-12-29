import { Module } from '@nestjs/common';
import { CatalogModule } from '../catalog/catalog.module.js';
import { FeedController } from './feed.controller.js';
import { FeedService } from './feed.service.js';

@Module({
  imports: [CatalogModule],
  controllers: [FeedController],
  providers: [FeedService],
})
export class FeedModule {}
