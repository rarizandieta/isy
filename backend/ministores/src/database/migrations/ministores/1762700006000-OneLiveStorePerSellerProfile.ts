import { MigrationInterface, QueryRunner } from 'typeorm';

/**
 * Una tienda VIVA por perfil vendedor (igual que una página por perfil en servicios).
 *
 * `AllowMultipleStoresPerSellerProfile` quitó el UNIQUE(seller_profile_id) para poder volver a
 * crear una tienda después de borrarla (el borrado es lógico y la fila conserva el perfil),
 * pero con eso también se permitían varias tiendas activas por perfil. Este índice parcial
 * solo cuenta las tiendas no borradas: se puede recrear tras borrar, y no hay dos vivas.
 * Otro negocio = otro perfil (identity permite N perfiles vendedor por usuario).
 */
export class OneLiveStorePerSellerProfile1762700006000 implements MigrationInterface {
  name = 'OneLiveStorePerSellerProfile1762700006000';

  public async up(queryRunner: QueryRunner): Promise<void> {
    await queryRunner.query(`
      CREATE UNIQUE INDEX uq_mini_stores_seller_profile_live
        ON mini_stores (seller_profile_id)
        WHERE deleted_at IS NULL
    `);
  }

  public async down(queryRunner: QueryRunner): Promise<void> {
    await queryRunner.query(`DROP INDEX IF EXISTS uq_mini_stores_seller_profile_live`);
  }
}
