-- Idempotent PostgreSQL schema for YourMacro
-- Based directly on the project's SQL schema

DO $$ BEGIN
    CREATE TYPE "gender_t" AS ENUM ('male', 'female');
EXCEPTION
    WHEN duplicate_object THEN NULL;
END $$;

DO $$ BEGIN
    CREATE TYPE "activityLevel_t" AS ENUM ('none', 'light', 'moderate', 'active', 'veryActive');
EXCEPTION
    WHEN duplicate_object THEN NULL;
END $$;

DO $$ BEGIN
    CREATE TYPE "goalType_t" AS ENUM ('loseWeight', 'maintain', 'gainWeight');
EXCEPTION
    WHEN duplicate_object THEN NULL;
END $$;

DO $$ BEGIN
    CREATE TYPE "mealType_t" AS ENUM ('breakfast', 'lunch', 'dinner', 'snack');
EXCEPTION
    WHEN duplicate_object THEN NULL;
END $$;

CREATE TABLE IF NOT EXISTS "users" (
	"id" uuid NOT NULL UNIQUE,
	"email" varchar(255) NOT NULL UNIQUE,
	"passwordHash" varchar(255) NOT NULL,
	"fristName" varchar(255) NOT NULL,
	"lastName" varchar(255) NOT NULL,
	"gender" "gender_t",
	"birthDate" date,
	"heightcm" decimal(5,2),
	"activityLevel" "activityLevel_t" NOT NULL,
	"createdAt" TIMESTAMPTZ NOT NULL DEFAULT now(),
	PRIMARY KEY("id")
);

CREATE TABLE IF NOT EXISTS "userGoals" (
	"id" uuid NOT NULL,
	"userID" uuid NOT NULL,
	"targetCalories" int NOT NULL,
	"targetProtein" decimal(6,2) NOT NULL,
	"targetCarbs" decimal(6,2) NOT NULL,
	"targetFats" decimal(6,2) NOT NULL,
	"targetWeight" decimal(6,2),
	"goalType" "goalType_t",
	"validFrom" date NOT NULL,
	"validTo" date,
	PRIMARY KEY("id")
);

CREATE TABLE IF NOT EXISTS "weightLoss" (
	"id" uuid NOT NULL,
	"userID" uuid NOT NULL,
	"weightKG" decimal(5,2) NOT NULL,
	"loggedAt" date NOT NULL,
	PRIMARY KEY("id")
);

CREATE TABLE IF NOT EXISTS "foodItems" (
	"id" uuid NOT NULL,
	"createdByUser" uuid,
	"name" varchar(255) NOT NULL,
	"brand" varchar(255),
	"barcode" varchar(255) UNIQUE,
	"caloriesPer100g" decimal(6,2) NOT NULL,
	"proteinPer100g" decimal(5,2) NOT NULL,
	"carbsPer100g" decimal(5,2) NOT NULL,
	"fatsPer100g" decimal(5,2) NOT NULL,
	"fiberPer100g" decimal(5,2),
	"sugarPer100g" decimal(5,2),
	"isVerified" boolean NOT NULL DEFAULT false,
	PRIMARY KEY("id")
);

CREATE TABLE IF NOT EXISTS "foodServingUnits" (
	"id" uuid NOT NULL,
	"foodItemID" uuid NOT NULL,
	"unitName" varchar(255) NOT NULL,
	"gramsEquivalent" decimal(7,2),
	PRIMARY KEY("id")
);

CREATE TABLE IF NOT EXISTS "recipes" (
	"id" uuid NOT NULL,
	"userID" uuid NOT NULL,
	"name" varchar(255) NOT NULL,
	"servingsCount" decimal(5,2) NOT NULL,
	"instructions" text,
	PRIMARY KEY("id")
);

CREATE TABLE IF NOT EXISTS "recipeIngredients" (
	"id" uuid NOT NULL,
	"foodItemID" uuid NOT NULL,
	"recipeID" uuid NOT NULL,
	"ammountGrams" decimal(7,2) NOT NULL,
	PRIMARY KEY("id")
);

CREATE TABLE IF NOT EXISTS "meals" (
	"id" uuid NOT NULL,
	"userID" uuid NOT NULL,
	"mealDate" date NOT NULL,
	"mealType" "mealType_t" NOT NULL,
	"createdAt" TIMESTAMPTZ NOT NULL DEFAULT now(),
	PRIMARY KEY("id")
);

CREATE TABLE IF NOT EXISTS "mealItems" (
	"id" uuid NOT NULL,
	"foodItemID" uuid,
	"mealID" uuid,
	"recipeID" uuid,
	"servindUnitID" uuid,
	"quantity" decimal(7,2) NOT NULL,
	"totalGrams" decimal(7,2) NOT NULL,
	"caloriesSnapshot" decimal(6,2) NOT NULL,
	"proteinSnapshot" decimal(6,2) NOT NULL,
	"carbsSnapshot" decimal(6,2) NOT NULL,
	"fatsSnapshot" decimal(6,2) NOT NULL,
	PRIMARY KEY("id")
);

CREATE TABLE IF NOT EXISTS "fridgeItems" (
	"id" uuid NOT NULL,
	"userID" uuid NOT NULL,
	"foodItemID" uuid NOT NULL,
	"amountGrams" decimal(7,2) NOT NULL,
	"expiresAt" date,
	"updatedAt" TIMESTAMPTZ NOT NULL DEFAULT now(),
	PRIMARY KEY("id")
);

DO $$ BEGIN
    ALTER TABLE "userGoals"
        ADD CONSTRAINT "fk_userGoals_users"
        FOREIGN KEY("userID") REFERENCES "users"("id")
        ON UPDATE NO ACTION ON DELETE CASCADE;
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

DO $$ BEGIN
    ALTER TABLE "weightLoss"
        ADD CONSTRAINT "fk_weightLoss_users"
        FOREIGN KEY("userID") REFERENCES "users"("id")
        ON UPDATE NO ACTION ON DELETE CASCADE;
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

DO $$ BEGIN
    ALTER TABLE "foodItems"
        ADD CONSTRAINT "fk_foodItems_users"
        FOREIGN KEY("createdByUser") REFERENCES "users"("id")
        ON UPDATE NO ACTION ON DELETE SET NULL;
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

DO $$ BEGIN
    ALTER TABLE "foodServingUnits"
        ADD CONSTRAINT "fk_foodServingUnits_foodItems"
        FOREIGN KEY("foodItemID") REFERENCES "foodItems"("id")
        ON UPDATE NO ACTION ON DELETE CASCADE;
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

DO $$ BEGIN
    ALTER TABLE "recipes"
        ADD CONSTRAINT "fk_recipes_users"
        FOREIGN KEY("userID") REFERENCES "users"("id")
        ON UPDATE NO ACTION ON DELETE CASCADE;
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

DO $$ BEGIN
    ALTER TABLE "recipeIngredients"
        ADD CONSTRAINT "fk_recipeIngredients_recipes"
        FOREIGN KEY("recipeID") REFERENCES "recipes"("id")
        ON UPDATE NO ACTION ON DELETE CASCADE;
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

DO $$ BEGIN
    ALTER TABLE "recipeIngredients"
        ADD CONSTRAINT "fk_recipeIngredients_foodItems"
        FOREIGN KEY("foodItemID") REFERENCES "foodItems"("id")
        ON UPDATE NO ACTION ON DELETE RESTRICT;
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

DO $$ BEGIN
    ALTER TABLE "meals"
        ADD CONSTRAINT "fk_meals_users"
        FOREIGN KEY("userID") REFERENCES "users"("id")
        ON UPDATE NO ACTION ON DELETE CASCADE;
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

DO $$ BEGIN
    ALTER TABLE "mealItems"
        ADD CONSTRAINT "fk_mealItems_meals"
        FOREIGN KEY("mealID") REFERENCES "meals"("id")
        ON UPDATE NO ACTION ON DELETE CASCADE;
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

DO $$ BEGIN
    ALTER TABLE "mealItems"
        ADD CONSTRAINT "fk_mealItems_foodItems"
        FOREIGN KEY("foodItemID") REFERENCES "foodItems"("id")
        ON UPDATE NO ACTION ON DELETE SET NULL;
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

DO $$ BEGIN
    ALTER TABLE "mealItems"
        ADD CONSTRAINT "fk_mealItems_recipes"
        FOREIGN KEY("recipeID") REFERENCES "recipes"("id")
        ON UPDATE NO ACTION ON DELETE SET NULL;
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

DO $$ BEGIN
    ALTER TABLE "mealItems"
        ADD CONSTRAINT "fk_mealItems_servingUnits"
        FOREIGN KEY("servindUnitID") REFERENCES "foodServingUnits"("id")
        ON UPDATE NO ACTION ON DELETE SET NULL;
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

DO $$ BEGIN
    ALTER TABLE "fridgeItems"
        ADD CONSTRAINT "fk_fridgeItems_users"
        FOREIGN KEY("userID") REFERENCES "users"("id")
        ON UPDATE NO ACTION ON DELETE CASCADE;
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

DO $$ BEGIN
    ALTER TABLE "fridgeItems"
        ADD CONSTRAINT "fk_fridgeItems_foodItems"
        FOREIGN KEY("foodItemID") REFERENCES "foodItems"("id")
        ON UPDATE NO ACTION ON DELETE CASCADE;
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

CREATE INDEX IF NOT EXISTS "idx_userGoals_userID" ON "userGoals"("userID");
CREATE INDEX IF NOT EXISTS "idx_weightLoss_userID" ON "weightLoss"("userID", "loggedAt");
CREATE INDEX IF NOT EXISTS "idx_meals_userID_date" ON "meals"("userID", "mealDate");
CREATE INDEX IF NOT EXISTS "idx_fridgeItems_userID" ON "fridgeItems"("userID");
