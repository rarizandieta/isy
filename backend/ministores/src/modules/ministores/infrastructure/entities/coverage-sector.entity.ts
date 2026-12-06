import { Column, Entity, PrimaryGeneratedColumn } from 'typeorm';

/**
 * Sector dentro de un condado (`coverage_zones`). `polygon` es la lista de vértices
 * `[lat, lng]` para resaltar el área en el mapa; nulo si aún no se ha dibujado.
 */
@Entity({ name: 'coverage_sectors' })
export class CoverageSectorEntity {
  @PrimaryGeneratedColumn({ type: 'bigint' })
  id!: string;

  @Column({ name: 'zone_id', type: 'bigint' })
  zoneId!: string;

  @Column({ type: 'varchar', length: 40 })
  code!: string;

  @Column({ type: 'varchar', length: 80 })
  name!: string;

  @Column({ type: 'int' })
  position!: number;

  @Column({ type: 'double precision', nullable: true })
  latitude!: number | null;

  @Column({ type: 'double precision', nullable: true })
  longitude!: number | null;

  @Column({ type: 'jsonb', nullable: true })
  polygon!: Array<[number, number]> | null;

  @Column({ name: 'is_active', type: 'boolean', default: true })
  isActive!: boolean;
}
