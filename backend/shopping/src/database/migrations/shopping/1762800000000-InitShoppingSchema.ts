import { MigrationInterface, QueryRunner } from 'typeorm';

export class InitShoppingSchema1762800000000 implements MigrationInterface {
  name = 'InitShoppingSchema1762800000000';

  public async up(queryRunner: QueryRunner): Promise<void> {
    // ── Enums ───────────────────────────────────────────────────────────
    await queryRunner.query(`
      CREATE TYPE address_type AS ENUM ('home', 'work', 'other');
      CREATE TYPE cart_status AS ENUM ('active', 'checked_out', 'abandoned', 'expired');
      CREATE TYPE fulfillment_type AS ENUM ('pickup', 'delivery', 'shipping');
      CREATE TYPE order_status AS ENUM (
        'pending_payment', 'payment_submitted', 'payment_verified',
        'confirmed', 'preparing', 'ready_for_pickup',
        'out_for_delivery', 'shipped', 'delivered',
        'cancelled', 'rejected', 'refunded'
      );
      CREATE TYPE payment_method AS ENUM ('cash', 'transfer', 'card');
      CREATE TYPE payment_status AS ENUM ('pending', 'submitted', 'verified', 'rejected', 'refunded');
      CREATE TYPE audit_action AS ENUM ('insert', 'update', 'delete', 'status_change');
    `);

    // ── buyer_addresses ─────────────────────────────────────────────────
    await queryRunner.query(`
      CREATE TABLE buyer_addresses (
        id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
        user_id BIGINT NOT NULL,
        label VARCHAR(80) NOT NULL,
        address_type address_type NOT NULL,
        contact_name VARCHAR(120) NOT NULL,
        phone VARCHAR(30),
        country VARCHAR(80) NOT NULL,
        state VARCHAR(80),
        city VARCHAR(80),
        zone VARCHAR(120),
        address_line1 VARCHAR(250) NOT NULL,
        address_line2 VARCHAR(250),
        reference TEXT,
        latitude NUMERIC(10,7),
        longitude NUMERIC(10,7),
        is_default BOOLEAN NOT NULL DEFAULT FALSE,
        is_active BOOLEAN NOT NULL DEFAULT TRUE,
        created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
        created_by BIGINT,
        updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
        updated_by BIGINT,
        deleted_at TIMESTAMPTZ
      );
    `);

    // ── carts ───────────────────────────────────────────────────────────
    await queryRunner.query(`
      CREATE TABLE carts (
        id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
        user_id BIGINT NOT NULL,
        store_id BIGINT NOT NULL,
        status cart_status NOT NULL DEFAULT 'active',
        currency_code CHAR(3) NOT NULL DEFAULT 'GTQ',
        notes TEXT,
        created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
        created_by BIGINT,
        updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
        updated_by BIGINT,
        deleted_at TIMESTAMPTZ
      );
    `);

    // ── cart_items ───────────────────────────────────────────────────────
    await queryRunner.query(`
      CREATE TABLE cart_items (
        id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
        cart_id BIGINT NOT NULL REFERENCES carts(id) ON DELETE CASCADE,
        product_id BIGINT NOT NULL,
        quantity INT NOT NULL,
        unit_price NUMERIC(12,2) NOT NULL,
        product_snapshot JSONB,
        created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
        created_by BIGINT,
        updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
        updated_by BIGINT,
        CONSTRAINT ck_cart_items_quantity CHECK (quantity > 0),
        CONSTRAINT ck_cart_items_price CHECK (unit_price >= 0)
      );
    `);

    // ── orders ──────────────────────────────────────────────────────────
    await queryRunner.query(`
      CREATE TABLE orders (
        id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
        user_id BIGINT NOT NULL,
        cart_id BIGINT REFERENCES carts(id),
        store_id BIGINT NOT NULL,
        address_id BIGINT REFERENCES buyer_addresses(id),
        order_number VARCHAR(50) NOT NULL UNIQUE,
        fulfillment_type fulfillment_type NOT NULL,
        currency_code CHAR(3) NOT NULL DEFAULT 'GTQ',
        subtotal NUMERIC(12,2) NOT NULL,
        delivery_fee NUMERIC(12,2) NOT NULL DEFAULT 0,
        total NUMERIC(12,2) NOT NULL,
        payment_method payment_method NOT NULL,
        status order_status NOT NULL DEFAULT 'pending_payment',
        notes TEXT,
        created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
        created_by BIGINT,
        updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
        updated_by BIGINT,
        CONSTRAINT ck_orders_subtotal CHECK (subtotal >= 0),
        CONSTRAINT ck_orders_delivery_fee CHECK (delivery_fee >= 0),
        CONSTRAINT ck_orders_total CHECK (total >= 0)
      );
    `);

    // ── order_items ─────────────────────────────────────────────────────
    await queryRunner.query(`
      CREATE TABLE order_items (
        id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
        order_id BIGINT NOT NULL REFERENCES orders(id) ON DELETE CASCADE,
        product_id BIGINT NOT NULL,
        quantity INT NOT NULL,
        unit_price NUMERIC(12,2) NOT NULL,
        total_price NUMERIC(12,2) NOT NULL,
        product_snapshot JSONB NOT NULL,
        created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
        CONSTRAINT ck_order_items_quantity CHECK (quantity > 0),
        CONSTRAINT ck_order_items_unit_price CHECK (unit_price >= 0),
        CONSTRAINT ck_order_items_total_price CHECK (total_price >= 0)
      );
    `);

    // ── order_payments ──────────────────────────────────────────────────
    await queryRunner.query(`
      CREATE TABLE order_payments (
        id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
        order_id BIGINT NOT NULL REFERENCES orders(id) ON DELETE CASCADE,
        payment_method payment_method NOT NULL,
        amount NUMERIC(12,2) NOT NULL,
        status payment_status NOT NULL DEFAULT 'pending',
        transaction_reference VARCHAR(255),
        payment_proof_url TEXT,
        gateway_name VARCHAR(50),
        gateway_transaction_id VARCHAR(255),
        gateway_response JSONB,
        processed_at TIMESTAMPTZ,
        created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
        created_by BIGINT,
        updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
        updated_by BIGINT,
        CONSTRAINT ck_order_payments_amount CHECK (amount >= 0)
      );
    `);

    // ── order_status_history ────────────────────────────────────────────
    await queryRunner.query(`
      CREATE TABLE order_status_history (
        id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
        order_id BIGINT NOT NULL REFERENCES orders(id) ON DELETE CASCADE,
        previous_status order_status,
        new_status order_status NOT NULL,
        changed_by BIGINT,
        comment TEXT,
        created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
      );
    `);

    // ── audit_logs ──────────────────────────────────────────────────────
    await queryRunner.query(`
      CREATE TABLE audit_logs (
        id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
        entity_name VARCHAR(80) NOT NULL,
        entity_id BIGINT NOT NULL,
        action audit_action NOT NULL,
        actor_profile_id BIGINT,
        request_id VARCHAR(100),
        changes JSONB,
        metadata JSONB,
        created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
      );
    `);

    // ── Indexes ─────────────────────────────────────────────────────────
    await queryRunner.query(`
      CREATE INDEX idx_buyer_addresses_user ON buyer_addresses(user_id);
      CREATE INDEX idx_buyer_addresses_default ON buyer_addresses(is_default);
      CREATE INDEX idx_buyer_addresses_lat_lng ON buyer_addresses(latitude, longitude);

      CREATE INDEX idx_carts_user ON carts(user_id);
      CREATE INDEX idx_carts_store ON carts(store_id);
      CREATE INDEX idx_carts_status ON carts(status);

      CREATE INDEX idx_cart_items_cart ON cart_items(cart_id);
      CREATE INDEX idx_cart_items_product ON cart_items(product_id);

      CREATE INDEX idx_orders_user ON orders(user_id);
      CREATE INDEX idx_orders_store ON orders(store_id);
      CREATE INDEX idx_orders_status ON orders(status);
      CREATE INDEX idx_orders_order_number ON orders(order_number);
      CREATE INDEX idx_orders_address ON orders(address_id);

      CREATE INDEX idx_order_items_order ON order_items(order_id);
      CREATE INDEX idx_order_items_product ON order_items(product_id);

      CREATE INDEX idx_order_payments_order ON order_payments(order_id);
      CREATE INDEX idx_order_payments_status ON order_payments(status);
      CREATE INDEX idx_order_payments_gateway_transaction ON order_payments(gateway_transaction_id);

      CREATE INDEX idx_order_status_history_order ON order_status_history(order_id);
      CREATE INDEX idx_order_status_history_created_at ON order_status_history(created_at);

      CREATE INDEX idx_audit_logs_entity ON audit_logs(entity_name, entity_id);
      CREATE INDEX idx_audit_logs_actor ON audit_logs(actor_profile_id);
      CREATE INDEX idx_audit_logs_created_at ON audit_logs(created_at);
    `);
  }

  public async down(queryRunner: QueryRunner): Promise<void> {
    // Drop indexes
    await queryRunner.query(`
      DROP INDEX IF EXISTS idx_audit_logs_created_at;
      DROP INDEX IF EXISTS idx_audit_logs_actor;
      DROP INDEX IF EXISTS idx_audit_logs_entity;
      DROP INDEX IF EXISTS idx_order_status_history_created_at;
      DROP INDEX IF EXISTS idx_order_status_history_order;
      DROP INDEX IF EXISTS idx_order_payments_gateway_transaction;
      DROP INDEX IF EXISTS idx_order_payments_status;
      DROP INDEX IF EXISTS idx_order_payments_order;
      DROP INDEX IF EXISTS idx_order_items_product;
      DROP INDEX IF EXISTS idx_order_items_order;
      DROP INDEX IF EXISTS idx_orders_address;
      DROP INDEX IF EXISTS idx_orders_order_number;
      DROP INDEX IF EXISTS idx_orders_status;
      DROP INDEX IF EXISTS idx_orders_store;
      DROP INDEX IF EXISTS idx_orders_user;
      DROP INDEX IF EXISTS idx_cart_items_product;
      DROP INDEX IF EXISTS idx_cart_items_cart;
      DROP INDEX IF EXISTS idx_carts_status;
      DROP INDEX IF EXISTS idx_carts_store;
      DROP INDEX IF EXISTS idx_carts_user;
      DROP INDEX IF EXISTS idx_buyer_addresses_lat_lng;
      DROP INDEX IF EXISTS idx_buyer_addresses_default;
      DROP INDEX IF EXISTS idx_buyer_addresses_user;
    `);

    // Drop tables (reverse order of creation)
    await queryRunner.query(`
      DROP TABLE IF EXISTS audit_logs;
      DROP TABLE IF EXISTS order_status_history;
      DROP TABLE IF EXISTS order_payments;
      DROP TABLE IF EXISTS order_items;
      DROP TABLE IF EXISTS orders;
      DROP TABLE IF EXISTS cart_items;
      DROP TABLE IF EXISTS carts;
      DROP TABLE IF EXISTS buyer_addresses;
    `);

    // Drop enums
    await queryRunner.query(`
      DROP TYPE IF EXISTS audit_action;
      DROP TYPE IF EXISTS payment_status;
      DROP TYPE IF EXISTS payment_method;
      DROP TYPE IF EXISTS order_status;
      DROP TYPE IF EXISTS fulfillment_type;
      DROP TYPE IF EXISTS cart_status;
      DROP TYPE IF EXISTS address_type;
    `);
  }
}
