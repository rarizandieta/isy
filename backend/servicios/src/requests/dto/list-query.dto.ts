import { Type } from 'class-transformer';
import { IsIn, IsInt, IsOptional, Max, Min } from 'class-validator';

/** Query de GET /service-requests/mine y /service-requests/received. */
export class ListQueryDto {
  /** new = nuevas · active = en curso (cotizada, aceptada, en proceso, lista) · closed = cerradas. */
  @IsOptional()
  @IsIn(['new', 'active', 'closed'])
  group?: 'new' | 'active' | 'closed';

  /** Solo en /received: limita a una de tus páginas. */
  @IsOptional()
  @Type(() => Number)
  @IsInt()
  @Min(1)
  @Max(2_147_483_647)
  pageId?: number;

  @IsOptional()
  @Type(() => Number)
  @IsInt()
  @Min(1)
  @Max(100)
  limit?: number;

  @IsOptional()
  @Type(() => Number)
  @IsInt()
  @Min(0)
  @Max(100_000)
  offset?: number;
}
