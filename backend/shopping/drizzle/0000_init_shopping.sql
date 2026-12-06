CREATE TYPE "public"."order_actor_role" AS ENUM('buyer', 'seller');--> statement-breakpoint
CREATE TYPE "public"."address_type" AS ENUM('home', 'work', 'other');--> statement-breakpoint
CREATE TYPE "public"."cart_status" AS ENUM('active', 'checked_out');--> statement-breakpoint
CREATE TYPE "public"."fulfillment_type" AS ENUM('pickup', 'delivery', 'shipping');--> statement-breakpoint
CREATE TYPE "public"."order_status" AS ENUM('pending_payment', 'payment_submitted', 'payment_verified', 'confirmed', 'preparing', 'ready_for_pickup', 'out_for_delivery', 'shipped', 'delivered', 'cancelled', 'rejected');--> statement-breakpoint
CREATE TYPE "public"."payment_method" AS ENUM('cash', 'transfer', 'card');--> statement-breakpoint
CREATE TABLE "buyer_addresses" (
	"id" serial PRIMARY KEY NOT NULL,
	"user_id" integer NOT NULL,
	"label" varchar(80) NOT NULL,
	"address_type" "address_type" DEFAULT 'home' NOT NULL,
	"contact_name" varchar(120) NOT NULL,
	"phone" varchar(30),
	"country" varchar(80) DEFAULT 'Guatemala' NOT NULL,
	"state" varchar(80),
	"city" varchar(80),
	"zone" varchar(120),
	"address_line1" varchar(250) NOT NULL,
	"address_line2" varchar(250),
	"reference" varchar(300),
	"latitude" numeric(10, 7),
	"longitude" numeric(10, 7),
	"is_default" boolean DEFAULT false NOT NULL,
	"deleted_at" timestamp with time zone,
	"created_at" timestamp with time zone DEFAULT now() NOT NULL,
	"created_by" integer,
	"updated_at" timestamp with time zone DEFAULT now() NOT NULL,
	"updated_by" integer,
	CONSTRAINT "buyer_addresses_coords_chk" CHECK (("buyer_addresses"."latitude" IS NULL) = ("buyer_addresses"."longitude" IS NULL)
        AND ("buyer_addresses"."latitude" IS NULL OR "buyer_addresses"."latitude" BETWEEN -90 AND 90)
        AND ("buyer_addresses"."longitude" IS NULL OR "buyer_addresses"."longitude" BETWEEN -180 AND 180))
);
--> statement-breakpoint
CREATE TABLE "cart_items" (
	"id" serial PRIMARY KEY NOT NULL,
	"cart_id" integer NOT NULL,
	"product_id" integer NOT NULL,
	"name" varchar(120) NOT NULL,
	"unit_name" varchar(60),
	"image_url" text,
	"unit_price" numeric(12, 2) NOT NULL,
	"quantity" integer NOT NULL,
	"created_at" timestamp with time zone DEFAULT now() NOT NULL,
	"created_by" integer,
	"updated_at" timestamp with time zone DEFAULT now() NOT NULL,
	"updated_by" integer,
	CONSTRAINT "cart_items_quantity_chk" CHECK ("cart_items"."quantity" BETWEEN 1 AND 999),
	CONSTRAINT "cart_items_price_chk" CHECK ("cart_items"."unit_price" >= 0)
);
--> statement-breakpoint
CREATE TABLE "carts" (
	"id" serial PRIMARY KEY NOT NULL,
	"user_id" integer NOT NULL,
	"buyer_profile_id" integer NOT NULL,
	"store_id" integer NOT NULL,
	"store_name" varchar(80) NOT NULL,
	"store_logo_url" text,
	"store_accent_color" varchar(7),
	"status" "cart_status" DEFAULT 'active' NOT NULL,
	"created_at" timestamp with time zone DEFAULT now() NOT NULL,
	"created_by" integer,
	"updated_at" timestamp with time zone DEFAULT now() NOT NULL,
	"updated_by" integer
);
--> statement-breakpoint
CREATE TABLE "order_events" (
	"id" serial PRIMARY KEY NOT NULL,
	"order_id" integer NOT NULL,
	"status" "order_status" NOT NULL,
	"note" varchar(500),
	"actor_role" "order_actor_role" NOT NULL,
	"actor_profile_id" integer,
	"at" timestamp with time zone DEFAULT now() NOT NULL,
	"created_at" timestamp with time zone DEFAULT now() NOT NULL,
	"created_by" integer,
	"updated_at" timestamp with time zone DEFAULT now() NOT NULL,
	"updated_by" integer
);
--> statement-breakpoint
CREATE TABLE "order_items" (
	"id" serial PRIMARY KEY NOT NULL,
	"order_id" integer NOT NULL,
	"product_id" integer NOT NULL,
	"name" varchar(120) NOT NULL,
	"unit_name" varchar(60),
	"image_url" text,
	"unit_price" numeric(12, 2) NOT NULL,
	"quantity" integer NOT NULL,
	"line_total" numeric(12, 2) NOT NULL,
	"created_at" timestamp with time zone DEFAULT now() NOT NULL,
	"created_by" integer,
	"updated_at" timestamp with time zone DEFAULT now() NOT NULL,
	"updated_by" integer,
	CONSTRAINT "order_items_quantity_chk" CHECK ("order_items"."quantity" BETWEEN 1 AND 999),
	CONSTRAINT "order_items_total_chk" CHECK ("order_items"."line_total" = "order_items"."unit_price" * "order_items"."quantity")
);
--> statement-breakpoint
CREATE TABLE "orders" (
	"id" serial PRIMARY KEY NOT NULL,
	"order_number" varchar(30) NOT NULL,
	"user_id" integer NOT NULL,
	"buyer_profile_id" integer NOT NULL,
	"store_id" integer NOT NULL,
	"seller_profile_id" integer NOT NULL,
	"store_name" varchar(80) NOT NULL,
	"store_logo_url" text,
	"cart_id" integer,
	"fulfillment_type" "fulfillment_type" NOT NULL,
	"payment_method" "payment_method" NOT NULL,
	"status" "order_status" DEFAULT 'pending_payment' NOT NULL,
	"currency_code" varchar(3) DEFAULT 'GTQ' NOT NULL,
	"subtotal" numeric(12, 2) NOT NULL,
	"delivery_fee" numeric(12, 2) DEFAULT '0' NOT NULL,
	"total" numeric(12, 2) NOT NULL,
	"delivery_address" jsonb,
	"notes" varchar(500),
	"payment_reference" varchar(120),
	"idempotency_key" varchar(80),
	"created_at" timestamp with time zone DEFAULT now() NOT NULL,
	"created_by" integer,
	"updated_at" timestamp with time zone DEFAULT now() NOT NULL,
	"updated_by" integer,
	CONSTRAINT "orders_amounts_chk" CHECK ("orders"."subtotal" >= 0 AND "orders"."delivery_fee" >= 0 AND "orders"."total" = "orders"."subtotal" + "orders"."delivery_fee"),
	CONSTRAINT "orders_address_chk" CHECK (("orders"."fulfillment_type" = 'pickup') OR ("orders"."delivery_address" IS NOT NULL))
);
--> statement-breakpoint
ALTER TABLE "cart_items" ADD CONSTRAINT "cart_items_cart_id_carts_id_fk" FOREIGN KEY ("cart_id") REFERENCES "public"."carts"("id") ON DELETE cascade ON UPDATE no action;--> statement-breakpoint
ALTER TABLE "order_events" ADD CONSTRAINT "order_events_order_id_orders_id_fk" FOREIGN KEY ("order_id") REFERENCES "public"."orders"("id") ON DELETE cascade ON UPDATE no action;--> statement-breakpoint
ALTER TABLE "order_items" ADD CONSTRAINT "order_items_order_id_orders_id_fk" FOREIGN KEY ("order_id") REFERENCES "public"."orders"("id") ON DELETE cascade ON UPDATE no action;--> statement-breakpoint
ALTER TABLE "orders" ADD CONSTRAINT "orders_cart_id_carts_id_fk" FOREIGN KEY ("cart_id") REFERENCES "public"."carts"("id") ON DELETE set null ON UPDATE no action;--> statement-breakpoint
CREATE INDEX "buyer_addresses_user_idx" ON "buyer_addresses" USING btree ("user_id");--> statement-breakpoint
CREATE UNIQUE INDEX "buyer_addresses_one_default_idx" ON "buyer_addresses" USING btree ("user_id") WHERE "buyer_addresses"."is_default" AND "buyer_addresses"."deleted_at" IS NULL;--> statement-breakpoint
CREATE UNIQUE INDEX "cart_items_cart_product_idx" ON "cart_items" USING btree ("cart_id","product_id");--> statement-breakpoint
CREATE INDEX "carts_user_status_idx" ON "carts" USING btree ("user_id","status");--> statement-breakpoint
CREATE UNIQUE INDEX "carts_one_active_per_store_idx" ON "carts" USING btree ("user_id","store_id") WHERE "carts"."status" = 'active';--> statement-breakpoint
CREATE INDEX "order_events_order_idx" ON "order_events" USING btree ("order_id","at");--> statement-breakpoint
CREATE INDEX "order_items_order_idx" ON "order_items" USING btree ("order_id");--> statement-breakpoint
CREATE UNIQUE INDEX "orders_number_idx" ON "orders" USING btree ("order_number");--> statement-breakpoint
CREATE UNIQUE INDEX "orders_user_idempotency_idx" ON "orders" USING btree ("user_id","idempotency_key") WHERE "orders"."idempotency_key" IS NOT NULL;--> statement-breakpoint
CREATE INDEX "orders_user_created_idx" ON "orders" USING btree ("user_id","created_at");--> statement-breakpoint
CREATE INDEX "orders_seller_status_idx" ON "orders" USING btree ("seller_profile_id","status","created_at");