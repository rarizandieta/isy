CREATE TABLE "service_page_images" (
	"id" serial PRIMARY KEY NOT NULL,
	"page_id" integer NOT NULL,
	"kind" varchar(5) NOT NULL,
	"mime_type" varchar(30) NOT NULL,
	"size_bytes" integer NOT NULL,
	"sha256" varchar(64) NOT NULL,
	"data" "bytea" NOT NULL,
	"created_at" timestamp with time zone DEFAULT now() NOT NULL,
	"created_by" integer,
	"updated_at" timestamp with time zone DEFAULT now() NOT NULL,
	"updated_by" integer,
	CONSTRAINT "service_page_images_kind_chk" CHECK ("service_page_images"."kind" IN ('logo','cover')),
	CONSTRAINT "service_page_images_size_chk" CHECK ("service_page_images"."size_bytes" > 0)
);
--> statement-breakpoint
ALTER TABLE "service_pages" ADD COLUMN "logo_image_id" integer;--> statement-breakpoint
ALTER TABLE "service_pages" ADD COLUMN "cover_image_id" integer;--> statement-breakpoint
ALTER TABLE "service_page_images" ADD CONSTRAINT "service_page_images_page_id_service_pages_id_fk" FOREIGN KEY ("page_id") REFERENCES "public"."service_pages"("id") ON DELETE cascade ON UPDATE no action;--> statement-breakpoint
CREATE INDEX "service_page_images_page_idx" ON "service_page_images" USING btree ("page_id");