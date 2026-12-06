import { MigrationInterface, QueryRunner } from 'typeorm';

/**
 * Sectores dentro de un condado (zona de cobertura) y cobertura de la tienda por sector.
 *
 * - `coverage_sectors`: catálogo de sectores de cada condado, con el polígono (lista de
 *   [lat, lng]) para resaltar el área en el mapa. `polygon` es nulo si el sector aún no se
 *   ha dibujado (la tienda igual lo puede marcar).
 * - `mini_store_coverage_sectors`: sectores concretos que cubre una tienda.
 *
 * Se conserva `mini_store_coverage_zones` con un significado claro: una fila ahí = la tienda
 * cubre TODO el condado (incluidos los sectores que se agreguen después). Una fila aquí =
 * solo ese sector. Por eso lo que las tiendas ya marcaron sigue valiendo como "todo el condado".
 *
 * Semilla: los 7 sectores de Condado Florenza (polígonos del KMZ trazado en Google My Maps;
 * Génova queda pendiente de dibujar).
 */
export class AddCoverageSectors1762700007000 implements MigrationInterface {
  name = 'AddCoverageSectors1762700007000';

  /** [lat, lng] de cada vértice, sin repetir el primero al final. */
  private static readonly FLORENZA: Array<{ code: string; name: string; polygon: Array<[number, number]> | null }> = [
    {
      code: 'venecia',
      name: 'Venecia',
      polygon: [
        [14.5397349, -90.3865055],
        [14.5388714, -90.3863001],
        [14.5387587, -90.3844026],
        [14.5396132, -90.3843628],
      ],
    },
    {
      code: 'napoles',
      name: 'Nápoles',
      polygon: [
        [14.5418766, -90.3859188],
        [14.5409902, -90.3864],
        [14.5401504, -90.3860874],
        [14.5400139, -90.3843248],
        [14.5412476, -90.3842573],
      ],
    },
    {
      code: 'rimini',
      name: 'Rímini',
      polygon: [
        [14.5413617, -90.3842696],
        [14.5421896, -90.3836688],
        [14.542507, -90.3838741],
        [14.5427533, -90.3842236],
        [14.5429373, -90.3846037],
        [14.5432637, -90.3851647],
        [14.5428809, -90.3857716],
        [14.5425189, -90.3859096],
        [14.5419492, -90.3859065],
      ],
    },
    {
      code: 'siena',
      name: 'Siena',
      polygon: [
        [14.5394751, -90.3838177],
        [14.5385404, -90.3838698],
        [14.5384455, -90.3829594],
        [14.5394157, -90.3825118],
      ],
    },
    {
      code: 'vicenza',
      name: 'Vicenza',
      polygon: [
        [14.5397414, -90.383792],
        [14.539731, -90.3825546],
        [14.5402295, -90.3825868],
        [14.5410465, -90.3821255],
        [14.5418634, -90.3821612],
        [14.5423065, -90.3831662],
        [14.541403, -90.3836919],
      ],
    },
    {
      code: 'turin',
      name: 'Turín',
      polygon: [
        [14.5445838, -90.3849539],
        [14.5434996, -90.3835505],
        [14.5463284, -90.3833059],
        [14.5463741, -90.3847135],
      ],
    },
    { code: 'genova', name: 'Génova', polygon: null },
  ];

  public async up(queryRunner: QueryRunner): Promise<void> {
    await queryRunner.query(`
      CREATE TABLE coverage_sectors (
        id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
        zone_id BIGINT NOT NULL REFERENCES coverage_zones(id) ON DELETE CASCADE,
        code VARCHAR(40) NOT NULL,
        name VARCHAR(80) NOT NULL,
        position INTEGER NOT NULL,
        latitude DOUBLE PRECISION,
        longitude DOUBLE PRECISION,
        polygon JSONB,
        is_active BOOLEAN NOT NULL DEFAULT TRUE,
        created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
        created_by BIGINT,
        updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
        updated_by BIGINT,
        CONSTRAINT uq_coverage_sectors_zone_code UNIQUE (zone_id, code),
        CONSTRAINT uq_coverage_sectors_zone_name UNIQUE (zone_id, name),
        CONSTRAINT chk_coverage_sectors_polygon CHECK (
          polygon IS NULL OR (jsonb_typeof(polygon) = 'array' AND jsonb_array_length(polygon) >= 3)
        )
      );
    `);

    await queryRunner.query(`
      CREATE TABLE mini_store_coverage_sectors (
        store_id BIGINT NOT NULL REFERENCES mini_stores(id) ON DELETE CASCADE,
        sector_id BIGINT NOT NULL REFERENCES coverage_sectors(id) ON DELETE CASCADE,
        created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
        created_by BIGINT,
        updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
        updated_by BIGINT,
        PRIMARY KEY (store_id, sector_id)
      );
    `);
    await queryRunner.query(
      `CREATE INDEX idx_mini_store_coverage_sectors_store ON mini_store_coverage_sectors (store_id);`,
    );

    const zone: Array<{ id: string }> = await queryRunner.query(
      `SELECT id FROM coverage_zones WHERE code = 'condado_florenza'`,
    );
    if (zone.length === 0) return; // BD sin la semilla de zonas: nada que sembrar.

    for (const [index, s] of AddCoverageSectors1762700007000.FLORENZA.entries()) {
      // Centro del sector = promedio de sus vértices (solo para centrar la cámara del mapa).
      const lat = s.polygon ? s.polygon.reduce((a, p) => a + p[0], 0) / s.polygon.length : null;
      const lng = s.polygon ? s.polygon.reduce((a, p) => a + p[1], 0) / s.polygon.length : null;
      await queryRunner.query(
        `INSERT INTO coverage_sectors (zone_id, code, name, position, latitude, longitude, polygon)
         VALUES ($1, $2, $3, $4, $5, $6, $7::jsonb)`,
        [zone[0].id, s.code, s.name, index + 1, lat, lng, s.polygon ? JSON.stringify(s.polygon) : null],
      );
    }
  }

  public async down(queryRunner: QueryRunner): Promise<void> {
    await queryRunner.query(`DROP TABLE IF EXISTS mini_store_coverage_sectors;`);
    await queryRunner.query(`DROP TABLE IF EXISTS coverage_sectors;`);
  }
}
