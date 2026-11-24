import { Controller, Get, Query } from '@nestjs/common';
import { Type } from 'class-transformer';
import { IsInt, IsOptional, Max, Min } from 'class-validator';
import { Public } from '../common/gateway-auth.guard.js';
import { FeedService } from './feed.service.js';

class FeedQueryDto {
  @IsOptional()
  @Type(() => Number)
  @IsInt()
  @Min(1)
  @Max(50)
  limit?: number;

  @IsOptional()
  @Type(() => Number)
  @IsInt()
  @Min(0)
  @Max(10_000)
  offset?: number;
}

/**
 * Feed PÚBLICO de servicios publicados (se puede navegar sin cuenta, igual que /feed de
 * ministores). Debe coincidir con la ruta pública `/service-feed` del gateway. Al ser
 * público, el tope de `limit` es 50 y solo se devuelven datos públicos.
 */
@Controller('service-feed')
export class FeedController {
  constructor(private readonly feed: FeedService) {}

  @Public()
  @Get()
  list(@Query() q: FeedQueryDto) {
    return this.feed.list(q.limit ?? 20, q.offset ?? 0);
  }
}
