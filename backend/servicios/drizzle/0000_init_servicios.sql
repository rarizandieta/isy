CREATE TYPE "public"."field_type" AS ENUM('text', 'long_text', 'number', 'choice', 'multi_choice', 'toggle', 'date', 'time', 'address', 'file', 'photo');--> statement-breakpoint
CREATE TYPE "public"."offering_status" AS ENUM('draft', 'published');--> statement-breakpoint
CREATE TYPE "public"."payment_method" AS ENUM('cash', 'transfer', 'card');--> statement-breakpoint
CREATE TYPE "public"."pricing_model" AS ENUM('fixed', 'from', 'per_unit', 'quote', 'free');--> statement-breakpoint
CREATE TYPE "public"."request_status" AS ENUM('pending', 'quoted', 'accepted', 'in_progress', 'ready', 'completed', 'rejected', 'cancelled');--> statement-breakpoint
CREATE TYPE "public"."service_flow" AS ENUM('booking', 'quote', 'order');--> statement-breakpoint
CREATE TYPE "public"."service_mode" AS ENUM('in_person', 'at_client', 'online');--> statement-breakpoint
CREATE TABLE "service_offerings" (
	"id" serial PRIMARY KEY NOT NULL,
	"page_id" integer NOT NULL,
	"name" varchar(100) NOT NULL,
	"description" text,
	"flow" "service_flow" DEFAULT 'quote' NOT NULL,
	"pricing" "pricing_model" DEFAULT 'quote' NOT NULL,
	"price" numeric(12, 2),
	"unit" varchar(24) DEFAULT 'servicio' NOT NULL,
	"duration_minutes" integer,
	"is_featured" boolean DEFAULT false NOT NULL,
	"status" "offering_status" DEFAULT 'draft' NOT NULL,
	"published_at" timestamp with time zone,
	"position" integer DEFAULT 0 NOT NULL,
	"deleted_at" timestamp with time zone,
	"created_at" timestamp with time zone DEFAULT now() NOT NULL,
	"created_by" integer,
	"updated_at" timestamp with time zone DEFAULT now() NOT NULL,
	"updated_by" integer,
	CONSTRAINT "service_offerings_price_chk" CHECK (("service_offerings"."pricing" IN ('fixed','from','per_unit') AND "service_offerings"."price" IS NOT NULL AND "service_offerings"."price" > 0)
        OR ("service_offerings"."pricing" IN ('quote','free') AND "service_offerings"."price" IS NULL)),
	CONSTRAINT "service_offerings_duration_chk" CHECK ("service_offerings"."duration_minutes" IS NULL OR "service_offerings"."duration_minutes" > 0)
);
--> statement-breakpoint
CREATE TABLE "service_pages" (
	"id" serial PRIMARY KEY NOT NULL,
	"provider_profile_id" integer NOT NULL,
	"provider_user_id" integer NOT NULL,
	"name" varchar(80) NOT NULL,
	"tagline" varchar(120),
	"description" text,
	"category" varchar(60) NOT NULL,
	"accent_color" varchar(7) DEFAULT '#1565C0' NOT NULL,
	"is_available" boolean DEFAULT true NOT NULL,
	"schedule" varchar(120),
	"zone" varchar(120),
	"modes" "service_mode"[] DEFAULT ARRAY['in_person']::service_mode[] NOT NULL,
	"payment_methods" "payment_method"[] DEFAULT ARRAY['cash']::payment_method[] NOT NULL,
	"deleted_at" timestamp with time zone,
	"created_at" timestamp with time zone DEFAULT now() NOT NULL,
	"created_by" integer,
	"updated_at" timestamp with time zone DEFAULT now() NOT NULL,
	"updated_by" integer,
	CONSTRAINT "service_pages_accent_hex_chk" CHECK ("service_pages"."accent_color" ~ '^#[0-9A-Fa-f]{6}$'),
	CONSTRAINT "service_pages_modes_chk" CHECK (cardinality("service_pages"."modes") >= 1),
	CONSTRAINT "service_pages_payments_chk" CHECK (cardinality("service_pages"."payment_methods") >= 1)
);
--> statement-breakpoint
CREATE TABLE "service_request_answers" (
	"id" serial PRIMARY KEY NOT NULL,
	"request_id" integer NOT NULL,
	"field_id" integer,
	"label" varchar(80) NOT NULL,
	"type" "field_type" NOT NULL,
	"value" text,
	"position" integer DEFAULT 0 NOT NULL,
	"created_at" timestamp with time zone DEFAULT now() NOT NULL,
	"created_by" integer,
	"updated_at" timestamp with time zone DEFAULT now() NOT NULL,
	"updated_by" integer
);
--> statement-breakpoint
CREATE TABLE "service_request_events" (
	"id" serial PRIMARY KEY NOT NULL,
	"request_id" integer NOT NULL,
	"status" "request_status" NOT NULL,
	"note" text,
	"actor_profile_id" integer,
	"at" timestamp with time zone DEFAULT now() NOT NULL,
	"created_at" timestamp with time zone DEFAULT now() NOT NULL,
	"created_by" integer,
	"updated_at" timestamp with time zone DEFAULT now() NOT NULL,
	"updated_by" integer
);
--> statement-breakpoint
CREATE TABLE "service_request_fields" (
	"id" serial PRIMARY KEY NOT NULL,
	"offering_id" integer NOT NULL,
	"label" varchar(80) NOT NULL,
	"type" "field_type" NOT NULL,
	"is_required" boolean DEFAULT false NOT NULL,
	"hint" varchar(120),
	"options" jsonb DEFAULT '[]'::jsonb NOT NULL,
	"is_quantity" boolean DEFAULT false NOT NULL,
	"position" integer DEFAULT 0 NOT NULL,
	"created_at" timestamp with time zone DEFAULT now() NOT NULL,
	"created_by" integer,
	"updated_at" timestamp with time zone DEFAULT now() NOT NULL,
	"updated_by" integer,
	CONSTRAINT "service_request_fields_quantity_chk" CHECK (NOT "service_request_fields"."is_quantity" OR "service_request_fields"."type" = 'number')
);
--> statement-breakpoint
CREATE TABLE "service_request_files" (
	"id" serial PRIMARY KEY NOT NULL,
	"request_id" integer NOT NULL,
	"answer_id" integer NOT NULL,
	"file_name" varchar(200) NOT NULL,
	"mime_type" varchar(100) NOT NULL,
	"size_bytes" integer NOT NULL,
	"sha256" varchar(64) NOT NULL,
	"data" "bytea" NOT NULL,
	"created_at" timestamp with time zone DEFAULT now() NOT NULL,
	"created_by" integer,
	"updated_at" timestamp with time zone DEFAULT now() NOT NULL,
	"updated_by" integer,
	CONSTRAINT "service_request_files_size_chk" CHECK ("service_request_files"."size_bytes" > 0)
);
--> statement-breakpoint
CREATE TABLE "service_requests" (
	"id" serial PRIMARY KEY NOT NULL,
	"page_id" integer NOT NULL,
	"offering_id" integer NOT NULL,
	"client_user_id" integer NOT NULL,
	"client_profile_id" integer NOT NULL,
	"client_name" varchar(120),
	"mode" "service_mode",
	"scheduled_at" timestamp with time zone,
	"note" text,
	"estimate" numeric(12, 2),
	"quote" numeric(12, 2),
	"status" "request_status" DEFAULT 'pending' NOT NULL,
	"page_name" varchar(80) NOT NULL,
	"offering_name" varchar(100) NOT NULL,
	"unit" varchar(24) NOT NULL,
	"flow" "service_flow" NOT NULL,
	"created_at" timestamp with time zone DEFAULT now() NOT NULL,
	"created_by" integer,
	"updated_at" timestamp with time zone DEFAULT now() NOT NULL,
	"updated_by" integer,
	CONSTRAINT "service_requests_estimate_chk" CHECK ("service_requests"."estimate" IS NULL OR "service_requests"."estimate" >= 0),
	CONSTRAINT "service_requests_quote_chk" CHECK ("service_requests"."quote" IS NULL OR "service_requests"."quote" > 0)
);
--> statement-breakpoint
ALTER TABLE "service_offerings" ADD CONSTRAINT "service_offerings_page_id_service_pages_id_fk" FOREIGN KEY ("page_id") REFERENCES "public"."service_pages"("id") ON DELETE cascade ON UPDATE no action;--> statement-breakpoint
ALTER TABLE "service_request_answers" ADD CONSTRAINT "service_request_answers_request_id_service_requests_id_fk" FOREIGN KEY ("request_id") REFERENCES "public"."service_requests"("id") ON DELETE cascade ON UPDATE no action;--> statement-breakpoint
ALTER TABLE "service_request_answers" ADD CONSTRAINT "service_request_answers_field_id_service_request_fields_id_fk" FOREIGN KEY ("field_id") REFERENCES "public"."service_request_fields"("id") ON DELETE set null ON UPDATE no action;--> statement-breakpoint
ALTER TABLE "service_request_events" ADD CONSTRAINT "service_request_events_request_id_service_requests_id_fk" FOREIGN KEY ("request_id") REFERENCES "public"."service_requests"("id") ON DELETE cascade ON UPDATE no action;--> statement-breakpoint
ALTER TABLE "service_request_fields" ADD CONSTRAINT "service_request_fields_offering_id_service_offerings_id_fk" FOREIGN KEY ("offering_id") REFERENCES "public"."service_offerings"("id") ON DELETE cascade ON UPDATE no action;--> statement-breakpoint
ALTER TABLE "service_request_files" ADD CONSTRAINT "service_request_files_request_id_service_requests_id_fk" FOREIGN KEY ("request_id") REFERENCES "public"."service_requests"("id") ON DELETE cascade ON UPDATE no action;--> statement-breakpoint
ALTER TABLE "service_request_files" ADD CONSTRAINT "service_request_files_answer_id_service_request_answers_id_fk" FOREIGN KEY ("answer_id") REFERENCES "public"."service_request_answers"("id") ON DELETE cascade ON UPDATE no action;--> statement-breakpoint
ALTER TABLE "service_requests" ADD CONSTRAINT "service_requests_page_id_service_pages_id_fk" FOREIGN KEY ("page_id") REFERENCES "public"."service_pages"("id") ON DELETE restrict ON UPDATE no action;--> statement-breakpoint
ALTER TABLE "service_requests" ADD CONSTRAINT "service_requests_offering_id_service_offerings_id_fk" FOREIGN KEY ("offering_id") REFERENCES "public"."service_offerings"("id") ON DELETE restrict ON UPDATE no action;--> statement-breakpoint
CREATE INDEX "service_offerings_page_status_idx" ON "service_offerings" USING btree ("page_id","status");--> statement-breakpoint
CREATE INDEX "service_pages_provider_profile_idx" ON "service_pages" USING btree ("provider_profile_id");--> statement-breakpoint
CREATE INDEX "service_request_answers_request_idx" ON "service_request_answers" USING btree ("request_id","position");--> statement-breakpoint
CREATE INDEX "service_request_events_request_idx" ON "service_request_events" USING btree ("request_id","at");--> statement-breakpoint
CREATE INDEX "service_request_fields_offering_idx" ON "service_request_fields" USING btree ("offering_id","position");--> statement-breakpoint
CREATE UNIQUE INDEX "service_request_fields_one_quantity_idx" ON "service_request_fields" USING btree ("offering_id") WHERE "service_request_fields"."is_quantity";--> statement-breakpoint
CREATE INDEX "service_request_files_request_idx" ON "service_request_files" USING btree ("request_id");--> statement-breakpoint
CREATE INDEX "service_request_files_answer_idx" ON "service_request_files" USING btree ("answer_id");--> statement-breakpoint
CREATE INDEX "service_requests_page_status_idx" ON "service_requests" USING btree ("page_id","status","created_at");--> statement-breakpoint
CREATE INDEX "service_requests_client_user_idx" ON "service_requests" USING btree ("client_user_id","created_at");