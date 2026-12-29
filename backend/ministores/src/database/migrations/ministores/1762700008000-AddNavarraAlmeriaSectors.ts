import { MigrationInterface, QueryRunner } from 'typeorm';

/**
 * Completa el catálogo de sectores con el segundo KMZ de Florenza (Google My Maps):
 *
 * - Florenza: Génova (ya existía sin ubicación, ahora lleva su punto) y Novara (nuevo).
 * - Valle de Navarra: el condado "Condominio Valle de Navarra" pasa a llamarse "Valle de
 *   Navarra" y recibe todos los sectores cuyo nombre dice Navarra. El condado "Pasaje de
 *   Navarra" se desactiva: ahora es un sector más (Pasaje Navarra).
 * - Condado Almería: Almazora, Paules, Cardelas y Villa Mena.
 *
 * Los sectores nuevos solo tienen punto (lat/lng), sin polígono: de esos no se conoce el
 * área que abarcan, así que en el mapa se marca el pin.
 *
 * Coberturas que las tiendas ya habían marcado con los dos condados de Navarra: se conservan
 * con el mismo alcance exacto, convertidas en el sector equivalente (Valle de Navarra y
 * Pasaje Navarra), no en "todo el condado".
 */
export class AddNavarraAlmeriaSectors1762700008000 implements MigrationInterface {
  name = 'AddNavarraAlmeriaSectors1762700008000';

  private static readonly NAVARRA: Array<[string, string, number, number]> = [
    ['pasaje_navarra', 'Pasaje Navarra', 14.5368794, -90.3806448],
    ['valle_navarra', 'Valle de Navarra', 14.5382631, -90.3812636],
    ['hacienda_navarra', 'Hacienda Navarra', 14.5395259, -90.3804635],
    ['vistas_navarra', 'Vistas de Navarra', 14.5406911, -90.3800027],
    ['celajes_navarra', 'Celajes de Navarra', 14.5422955, -90.3797854],
  ];

  private static readonly ALMERIA: Array<[string, string, number, number]> = [
    ['almazora', 'Almazora', 14.5387915, -90.3927558],
    ['paules', 'Paules', 14.5406922, -90.3927011],
    ['cardelas', 'Cardelas', 14.5408713, -90.3923918],
    ['villa_mena', 'Villa Mena', 14.5417816, -90.3925669],
  ];

  private async zoneId(q: QueryRunner, code: string): Promise<string | null> {
    const rows: Array<{ id: string }> = await q.query(`SELECT id FROM coverage_zones WHERE code = $1`, [code]);
    return rows[0]?.id ?? null;
  }

  private async addSectors(
    q: QueryRunner,
    zoneId: string,
    sectors: Array<[string, string, number, number]>,
    firstPosition: number,
  ) {
    for (const [i, [code, name, lat, lng]] of sectors.entries()) {
      await q.query(
        `INSERT INTO coverage_sectors (zone_id, code, name, position, latitude, longitude)
         VALUES ($1, $2, $3, $4, $5, $6)
         ON CONFLICT (zone_id, code) DO NOTHING`,
        [zoneId, code, name, firstPosition + i, lat, lng],
      );
    }
  }

  public async up(q: QueryRunner): Promise<void> {
    // --- Florenza: punto de Génova + Novara ---------------------------------------------
    const florenza = await this.zoneId(q, 'condado_florenza');
    if (florenza) {
      await q.query(
        `UPDATE coverage_sectors SET latitude = $1, longitude = $2, updated_at = NOW()
         WHERE zone_id = $3 AND code = 'genova'`,
        [14.5475136, -90.3844474, florenza],
      );
      await this.addSectors(q, florenza, [['novara', 'Novara', 14.549043, -90.3845449]], 8);
    }

    // --- Almería ------------------------------------------------------------------------
    const almeria = await this.zoneId(q, 'condado_almeria');
    if (almeria) await this.addSectors(q, almeria, AddNavarraAlmeriaSectors1762700008000.ALMERIA, 1);

    // --- Navarra ------------------------------------------------------------------------
    const valle = await this.zoneId(q, 'condominio_valle_navarra');
    const pasaje = await this.zoneId(q, 'pasaje_navarra');
    if (!valle) return; // BD sin la semilla de zonas: nada más que hacer.

    const nav = AddNavarraAlmeriaSectors1762700008000.NAVARRA;
    const lat = nav.reduce((a, s) => a + s[2], 0) / nav.length;
    const lng = nav.reduce((a, s) => a + s[3], 0) / nav.length;

    // Antes de tocar nada, qué tiendas tenían cada condado antiguo.
    const hadValle: Array<{ store_id: string }> = await q.query(
      `SELECT store_id FROM mini_store_coverage_zones WHERE zone_id = $1`,
      [valle],
    );
    const hadPasaje: Array<{ store_id: string }> = pasaje
      ? await q.query(`SELECT store_id FROM mini_store_coverage_zones WHERE zone_id = $1`, [pasaje])
      : [];

    await q.query(`DELETE FROM mini_store_coverage_zones WHERE zone_id = ANY($1::bigint[])`, [
      [valle, pasaje].filter(Boolean),
    ]);
    await q.query(
      `UPDATE coverage_zones SET name = 'Valle de Navarra', latitude = $1, longitude = $2, updated_at = NOW()
       WHERE id = $3`,
      [lat, lng, valle],
    );
    if (pasaje) await q.query(`UPDATE coverage_zones SET is_active = FALSE, updated_at = NOW() WHERE id = $1`, [pasaje]);

    await this.addSectors(q, valle, nav, 1);

    const sectorId = async (code: string): Promise<string> =>
      (await q.query(`SELECT id FROM coverage_sectors WHERE zone_id = $1 AND code = $2`, [valle, code]))[0].id;
    for (const [rows, code] of [
      [hadValle, 'valle_navarra'],
      [hadPasaje, 'pasaje_navarra'],
    ] as const) {
      if (rows.length === 0) continue;
      const sid = await sectorId(code);
      for (const r of rows) {
        await q.query(
          `INSERT INTO mini_store_coverage_sectors (store_id, sector_id) VALUES ($1, $2) ON CONFLICT DO NOTHING`,
          [r.store_id, sid],
        );
      }
    }
  }

  public async down(q: QueryRunner): Promise<void> {
    const almeria = await this.zoneId(q, 'condado_almeria');
    const valle = await this.zoneId(q, 'condominio_valle_navarra');
    const florenza = await this.zoneId(q, 'condado_florenza');
    if (almeria) await q.query(`DELETE FROM coverage_sectors WHERE zone_id = $1`, [almeria]);
    if (valle) {
      await q.query(`DELETE FROM coverage_sectors WHERE zone_id = $1`, [valle]);
      await q.query(`UPDATE coverage_zones SET name = 'Condominio Valle de Navarra' WHERE id = $1`, [valle]);
    }
    await q.query(`UPDATE coverage_zones SET is_active = TRUE WHERE code = 'pasaje_navarra'`);
    if (florenza) {
      await q.query(`DELETE FROM coverage_sectors WHERE zone_id = $1 AND code = 'novara'`, [florenza]);
      await q.query(`UPDATE coverage_sectors SET latitude = NULL, longitude = NULL WHERE zone_id = $1 AND code = 'genova'`, [
        florenza,
      ]);
    }
  }
}
