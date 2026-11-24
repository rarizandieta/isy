DROP INDEX "profiles_user_type_unique";--> statement-breakpoint
CREATE UNIQUE INDEX "profiles_user_name_unique" ON "profiles" USING btree ("user_id",lower("display_name"));--> statement-breakpoint
CREATE INDEX "profiles_user_type_idx" ON "profiles" USING btree ("user_id","type");