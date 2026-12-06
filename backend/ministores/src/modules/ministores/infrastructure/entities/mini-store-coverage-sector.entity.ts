import { Entity, PrimaryColumn } from 'typeorm';

/**
 * Sectores concretos que cubre una tienda (puente N:M entre `mini_stores` y
 * `coverage_sectors`). Si la tienda cubre TODO el condado, el registro está en
 * `mini_store_coverage_zones` y aquí no se guardan sectores de ese condado.
 */
@Entity({ name: 'mini_store_coverage_sectors' })
export class MiniStoreCoverageSectorEntity {
  @PrimaryColumn({ name: 'store_id', type: 'bigint' })
  storeId!: string;

  @PrimaryColumn({ name: 'sector_id', type: 'bigint' })
  sectorId!: string;
}
