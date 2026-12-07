using LocalApi.Models;
using Microsoft.AspNetCore.Identity;
using Npgsql;

namespace LocalApi.Data;

public static class DatabaseInitializer
{
    public static readonly Guid SystemCatalogUserId = Guid.Parse("11111111-1111-1111-1111-111111111111");
    public static readonly Guid DemoUserId = Guid.Parse("22222222-2222-2222-2222-222222222222");

    public static async Task InitializeAsync(NpgsqlDataSource dataSource, ILogger logger)
    {
        NpgsqlConnection? conn = null;
        for (var attempt = 1; attempt <= 20; attempt++)
        {
            try
            {
                conn = await dataSource.OpenConnectionAsync();
                break;
            }
            catch (Exception ex) when (attempt < 20)
            {
                logger.LogWarning("Waiting for PostgreSQL (attempt {Attempt}/20): {Message}", attempt, ex.Message);
                await Task.Delay(TimeSpan.FromSeconds(2));
            }
        }

        if (conn == null)
        {
            throw new InvalidOperationException("Could not connect to PostgreSQL database.");
        }

        await using (conn)
        {
            await EnsureSchemaAsync(conn);
            await SeedInitialDataAsync(conn, logger);
        }
    }

    private static async Task EnsureSchemaAsync(NpgsqlConnection conn)
    {
        const string schemaSql = """
            DO $$ BEGIN
                CREATE TYPE "gender_t" AS ENUM ('male', 'female');
            EXCEPTION WHEN duplicate_object THEN NULL; END $$;

            DO $$ BEGIN
                CREATE TYPE "activityLevel_t" AS ENUM ('none', 'light', 'moderate', 'active', 'veryActive');
            EXCEPTION WHEN duplicate_object THEN NULL; END $$;

            DO $$ BEGIN
                CREATE TYPE "goalType_t" AS ENUM ('loseWeight', 'maintain', 'gainWeight');
            EXCEPTION WHEN duplicate_object THEN NULL; END $$;

            DO $$ BEGIN
                CREATE TYPE "mealType_t" AS ENUM ('breakfast', 'lunch', 'dinner', 'snack');
            EXCEPTION WHEN duplicate_object THEN NULL; END $$;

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
                ALTER TABLE "userGoals" ADD CONSTRAINT "fk_userGoals_users"
                FOREIGN KEY("userID") REFERENCES "users"("id") ON UPDATE NO ACTION ON DELETE CASCADE;
            EXCEPTION WHEN duplicate_object THEN NULL; END $$;

            DO $$ BEGIN
                ALTER TABLE "weightLoss" ADD CONSTRAINT "fk_weightLoss_users"
                FOREIGN KEY("userID") REFERENCES "users"("id") ON UPDATE NO ACTION ON DELETE CASCADE;
            EXCEPTION WHEN duplicate_object THEN NULL; END $$;

            DO $$ BEGIN
                ALTER TABLE "foodItems" ADD CONSTRAINT "fk_foodItems_users"
                FOREIGN KEY("createdByUser") REFERENCES "users"("id") ON UPDATE NO ACTION ON DELETE SET NULL;
            EXCEPTION WHEN duplicate_object THEN NULL; END $$;

            DO $$ BEGIN
                ALTER TABLE "foodServingUnits" ADD CONSTRAINT "fk_foodServingUnits_foodItems"
                FOREIGN KEY("foodItemID") REFERENCES "foodItems"("id") ON UPDATE NO ACTION ON DELETE CASCADE;
            EXCEPTION WHEN duplicate_object THEN NULL; END $$;

            DO $$ BEGIN
                ALTER TABLE "recipes" ADD CONSTRAINT "fk_recipes_users"
                FOREIGN KEY("userID") REFERENCES "users"("id") ON UPDATE NO ACTION ON DELETE CASCADE;
            EXCEPTION WHEN duplicate_object THEN NULL; END $$;

            DO $$ BEGIN
                ALTER TABLE "recipeIngredients" ADD CONSTRAINT "fk_recipeIngredients_recipes"
                FOREIGN KEY("recipeID") REFERENCES "recipes"("id") ON UPDATE NO ACTION ON DELETE CASCADE;
            EXCEPTION WHEN duplicate_object THEN NULL; END $$;

            DO $$ BEGIN
                ALTER TABLE "recipeIngredients" ADD CONSTRAINT "fk_recipeIngredients_foodItems"
                FOREIGN KEY("foodItemID") REFERENCES "foodItems"("id") ON UPDATE NO ACTION ON DELETE RESTRICT;
            EXCEPTION WHEN duplicate_object THEN NULL; END $$;

            DO $$ BEGIN
                ALTER TABLE "meals" ADD CONSTRAINT "fk_meals_users"
                FOREIGN KEY("userID") REFERENCES "users"("id") ON UPDATE NO ACTION ON DELETE CASCADE;
            EXCEPTION WHEN duplicate_object THEN NULL; END $$;

            DO $$ BEGIN
                ALTER TABLE "mealItems" ADD CONSTRAINT "fk_mealItems_meals"
                FOREIGN KEY("mealID") REFERENCES "meals"("id") ON UPDATE NO ACTION ON DELETE CASCADE;
            EXCEPTION WHEN duplicate_object THEN NULL; END $$;

            DO $$ BEGIN
                ALTER TABLE "mealItems" ADD CONSTRAINT "fk_mealItems_foodItems"
                FOREIGN KEY("foodItemID") REFERENCES "foodItems"("id") ON UPDATE NO ACTION ON DELETE SET NULL;
            EXCEPTION WHEN duplicate_object THEN NULL; END $$;

            DO $$ BEGIN
                ALTER TABLE "mealItems" ADD CONSTRAINT "fk_mealItems_recipes"
                FOREIGN KEY("recipeID") REFERENCES "recipes"("id") ON UPDATE NO ACTION ON DELETE SET NULL;
            EXCEPTION WHEN duplicate_object THEN NULL; END $$;

            DO $$ BEGIN
                ALTER TABLE "mealItems" ADD CONSTRAINT "fk_mealItems_servingUnits"
                FOREIGN KEY("servindUnitID") REFERENCES "foodServingUnits"("id") ON UPDATE NO ACTION ON DELETE SET NULL;
            EXCEPTION WHEN duplicate_object THEN NULL; END $$;

            DO $$ BEGIN
                ALTER TABLE "fridgeItems" ADD CONSTRAINT "fk_fridgeItems_users"
                FOREIGN KEY("userID") REFERENCES "users"("id") ON UPDATE NO ACTION ON DELETE CASCADE;
            EXCEPTION WHEN duplicate_object THEN NULL; END $$;

            DO $$ BEGIN
                ALTER TABLE "fridgeItems" ADD CONSTRAINT "fk_fridgeItems_foodItems"
                FOREIGN KEY("foodItemID") REFERENCES "foodItems"("id") ON UPDATE NO ACTION ON DELETE CASCADE;
            EXCEPTION WHEN duplicate_object THEN NULL; END $$;

            CREATE INDEX IF NOT EXISTS "idx_userGoals_userID" ON "userGoals"("userID");
            CREATE INDEX IF NOT EXISTS "idx_weightLoss_userID" ON "weightLoss"("userID", "loggedAt");
            CREATE INDEX IF NOT EXISTS "idx_meals_userID_date" ON "meals"("userID", "mealDate");
            CREATE INDEX IF NOT EXISTS "idx_fridgeItems_userID" ON "fridgeItems"("userID");
            """;

        await using var cmd = new NpgsqlCommand(schemaSql, conn);
        await cmd.ExecuteNonQueryAsync();
    }

    private static async Task SeedInitialDataAsync(NpgsqlConnection conn, ILogger logger)
    {
        await using (var checkCmd = new NpgsqlCommand("""SELECT COUNT(*) FROM "foodItems" WHERE "isVerified" = true;""", conn))
        {
            var count = (long)(await checkCmd.ExecuteScalarAsync() ?? 0L);
            if (count > 0)
            {
                return;
            }
        }

        logger.LogInformation("Seeding YourMacro starter products, recipes, and demo account...");
        var hasher = new PasswordHasher<UserAccount>();

        await using var tx = await conn.BeginTransactionAsync();

        var systemUser = new UserAccount { Id = SystemCatalogUserId, Email = "katalog@yourmacro.pl" };
        var systemHash = hasher.HashPassword(systemUser, "SystemCatalog_DisabledLogin_2026!");

        var demoUser = new UserAccount { Id = DemoUserId, Email = "demo@yourmacro.pl" };
        var demoHash = hasher.HashPassword(demoUser, "Demo123!");

        const string insertUserSql = """
            INSERT INTO "users" ("id", "email", "passwordHash", "fristName", "lastName", "gender", "birthDate", "heightcm", "activityLevel")
            VALUES (@id, @email, @hash, @firstName, @lastName, CAST(@gender AS "gender_t"), @birthDate, @height, CAST(@activity AS "activityLevel_t"))
            ON CONFLICT ("id") DO NOTHING;
            """;

        await using (var cmd = new NpgsqlCommand(insertUserSql, conn, tx))
        {
            cmd.Parameters.AddWithValue("id", SystemCatalogUserId);
            cmd.Parameters.AddWithValue("email", "katalog@yourmacro.pl");
            cmd.Parameters.AddWithValue("hash", systemHash);
            cmd.Parameters.AddWithValue("firstName", "Katalog");
            cmd.Parameters.AddWithValue("lastName", "YourMacro");
            cmd.Parameters.Add(DbHelpers.TextParam("gender", null));
            cmd.Parameters.Add(DbHelpers.DateParam("birthDate", null));
            cmd.Parameters.Add(DbHelpers.DecimalParam("height", null));
            cmd.Parameters.AddWithValue("activity", "moderate");
            await cmd.ExecuteNonQueryAsync();
        }

        await using (var cmd = new NpgsqlCommand(insertUserSql, conn, tx))
        {
            cmd.Parameters.AddWithValue("id", DemoUserId);
            cmd.Parameters.AddWithValue("email", "demo@yourmacro.pl");
            cmd.Parameters.AddWithValue("hash", demoHash);
            cmd.Parameters.AddWithValue("firstName", "Jan");
            cmd.Parameters.AddWithValue("lastName", "Kowalski");
            cmd.Parameters.Add(DbHelpers.TextParam("gender", "male"));
            cmd.Parameters.Add(DbHelpers.DateParam("birthDate", new DateOnly(2001, 5, 14)));
            cmd.Parameters.Add(DbHelpers.DecimalParam("height", 180m));
            cmd.Parameters.AddWithValue("activity", "active");
            await cmd.ExecuteNonQueryAsync();
        }

        var foods = new List<(Guid Id, string Name, string? Brand, decimal Kcal, decimal P, decimal C, decimal F, decimal Fiber, decimal Sugar, (string Unit, decimal Grams)[] Units)>
        {
            (Guid.Parse("30000000-0000-0000-0000-000000000001"), "Pierś z kurczaka (surowa)", "Katalog", 99m, 21.5m, 0m, 1.3m, 0m, 0m, [("porcja", 200m), ("filet", 180m)]),
            (Guid.Parse("30000000-0000-0000-0000-000000000002"), "Ryż biały", "Katalog", 344m, 6.7m, 78.9m, 0.7m, 2.4m, 0.2m, [("woreczek", 100m), ("porcja", 80m)]),
            (Guid.Parse("30000000-0000-0000-0000-000000000003"), "Jajko kurze", "Katalog", 143m, 12.5m, 0.7m, 9.7m, 0m, 0.4m, [("sztuka (M)", 55m), ("sztuka (L)", 63m)]),
            (Guid.Parse("30000000-0000-0000-0000-000000000004"), "Płatki owsiane górskie", "Katalog", 366m, 11.9m, 62.4m, 7.2m, 6.9m, 0.9m, [("łyżka", 10m), ("szklanka", 90m)]),
            (Guid.Parse("30000000-0000-0000-0000-000000000005"), "Mleko spożywcze 2%", "Mlekovita", 51m, 3.3m, 4.9m, 2.0m, 0m, 4.9m, [("szklanka", 250m)]),
            (Guid.Parse("30000000-0000-0000-0000-000000000006"), "Jogurt naturalny Skyr", "Piątnica", 64m, 12.0m, 4.1m, 0m, 0m, 4.1m, [("opakowanie", 150m)]),
            (Guid.Parse("30000000-0000-0000-0000-000000000007"), "Banan", "Katalog", 89m, 1.1m, 22.8m, 0.3m, 2.6m, 12.2m, [("sztuka", 120m)]),
            (Guid.Parse("30000000-0000-0000-0000-000000000008"), "Twaróg chudy", "Piątnica", 86m, 18.0m, 3.5m, 0m, 0m, 3.5m, [("kostka", 250m), ("plaster", 50m)]),
            (Guid.Parse("30000000-0000-0000-0000-000000000009"), "Oliwa z oliwek Extra Virgin", "Katalog", 884m, 0m, 0m, 100m, 0m, 0m, [("łyżka", 10m), ("łyżeczka", 5m)]),
            (Guid.Parse("30000000-0000-0000-0000-000000000010"), "Chleb żytni razowy", "Piekarnia", 218m, 6.4m, 43.2m, 1.7m, 8.4m, 2.1m, [("kromka", 35m)]),
            (Guid.Parse("30000000-0000-0000-0000-000000000011"), "Awokado", "Katalog", 160m, 2.0m, 8.5m, 14.7m, 6.7m, 0.7m, [("połówka", 70m), ("sztuka", 140m)]),
            (Guid.Parse("30000000-0000-0000-0000-000000000012"), "Pomidor", "Katalog", 18m, 0.9m, 3.9m, 0.2m, 1.2m, 2.6m, [("sztuka", 130m)]),
            (Guid.Parse("30000000-0000-0000-0000-000000000013"), "Papryka czerwona", "Katalog", 31m, 1.0m, 6.0m, 0.3m, 2.1m, 4.2m, [("sztuka", 160m)]),
            (Guid.Parse("30000000-0000-0000-0000-000000000014"), "Makaron pełnoziarnisty", "Lubella", 345m, 13.5m, 64.0m, 2.5m, 8.2m, 3.0m, [("porcja", 85m)]),
            (Guid.Parse("30000000-0000-0000-0000-000000000015"), "Łosoś świeży (filet)", "Katalog", 208m, 20.4m, 0m, 13.4m, 0m, 0m, [("filet", 150m)]),
            (Guid.Parse("30000000-0000-0000-0000-000000000016"), "Orzechy włoskie", "Katalog", 654m, 15.2m, 13.7m, 65.2m, 6.7m, 2.6m, [("garść", 30m), ("łyżka", 15m)])
        };

        const string insertFoodSql = """
            INSERT INTO "foodItems" (
                "id", "createdByUser", "name", "brand", "caloriesPer100g",
                "proteinPer100g", "carbsPer100g", "fatsPer100g", "fiberPer100g", "sugarPer100g", "isVerified"
            )
            VALUES (@id, @user, @name, @brand, @kcal, @p, @c, @f, @fiber, @sugar, true)
            ON CONFLICT ("id") DO NOTHING;
            """;

        const string insertUnitSql = """
            INSERT INTO "foodServingUnits" ("id", "foodItemID", "unitName", "gramsEquivalent")
            VALUES (@id, @foodId, @unitName, @grams);
            """;

        foreach (var food in foods)
        {
            await using (var cmd = new NpgsqlCommand(insertFoodSql, conn, tx))
            {
                cmd.Parameters.AddWithValue("id", food.Id);
                cmd.Parameters.AddWithValue("user", SystemCatalogUserId);
                cmd.Parameters.AddWithValue("name", food.Name);
                cmd.Parameters.Add(DbHelpers.TextParam("brand", food.Brand));
                cmd.Parameters.AddWithValue("kcal", food.Kcal);
                cmd.Parameters.AddWithValue("p", food.P);
                cmd.Parameters.AddWithValue("c", food.C);
                cmd.Parameters.AddWithValue("f", food.F);
                cmd.Parameters.AddWithValue("fiber", food.Fiber);
                cmd.Parameters.AddWithValue("sugar", food.Sugar);
                await cmd.ExecuteNonQueryAsync();
            }

            foreach (var unit in food.Units)
            {
                await using var uCmd = new NpgsqlCommand(insertUnitSql, conn, tx);
                uCmd.Parameters.AddWithValue("id", Guid.NewGuid());
                uCmd.Parameters.AddWithValue("foodId", food.Id);
                uCmd.Parameters.AddWithValue("unitName", unit.Unit);
                uCmd.Parameters.AddWithValue("grams", unit.Grams);
                await uCmd.ExecuteNonQueryAsync();
            }
        }

        var recipes = new List<(Guid Id, string Name, decimal Servings, string Instructions, (Guid FoodId, decimal Grams)[] Ingredients)>
        {
            (
                Guid.Parse("40000000-0000-0000-0000-000000000001"),
                "Owsianka białkowa ze skyrem i bananem",
                1m,
                "1. Zagotuj mleko i wsyp płatki owsiane. Gotuj na małym ogniu ok. 4-5 minut.\n2. Przełóż do miski, wymieszaj ze skyrem.\n3. Na wierzch połóż pokrojonego banana i posiekane orzechy włoskie.",
                [
                    (Guid.Parse("30000000-0000-0000-0000-000000000004"), 60m),
                    (Guid.Parse("30000000-0000-0000-0000-000000000005"), 180m),
                    (Guid.Parse("30000000-0000-0000-0000-000000000006"), 150m),
                    (Guid.Parse("30000000-0000-0000-0000-000000000007"), 120m),
                    (Guid.Parse("30000000-0000-0000-0000-000000000016"), 15m)
                ]
            ),
            (
                Guid.Parse("40000000-0000-0000-0000-000000000002"),
                "Kurczak z ryżem i papryką",
                1m,
                "1. Ugotuj ryż według instrukcji na opakowaniu.\n2. Pierś z kurczaka i paprykę pokrój w kostkę, dopraw ulubionymi przyprawami.\n3. Podsmaż kurczaka z papryką na oliwie z oliwek przez 8-10 minut, na koniec dodaj pokrojonego pomidora i podaj z ryżem.",
                [
                    (Guid.Parse("30000000-0000-0000-0000-000000000001"), 200m),
                    (Guid.Parse("30000000-0000-0000-0000-000000000002"), 80m),
                    (Guid.Parse("30000000-0000-0000-0000-000000000009"), 10m),
                    (Guid.Parse("30000000-0000-0000-0000-000000000013"), 120m),
                    (Guid.Parse("30000000-0000-0000-0000-000000000012"), 100m)
                ]
            ),
            (
                Guid.Parse("40000000-0000-0000-0000-000000000003"),
                "Jajecznica z awokado na chlebie żytnim",
                1m,
                "1. Roztrzep 3 jajka ze szczyptą soli i usmaż delikatną jajecznicę na patelni.\n2. Na kromki chleba żytniego rozgnieć połówkę awokado.\n3. Podaj jajecznicę z grzankami i pokrojonym pomidorem.",
                [
                    (Guid.Parse("30000000-0000-0000-0000-000000000003"), 165m),
                    (Guid.Parse("30000000-0000-0000-0000-000000000010"), 70m),
                    (Guid.Parse("30000000-0000-0000-0000-000000000011"), 70m),
                    (Guid.Parse("30000000-0000-0000-0000-000000000012"), 130m)
                ]
            ),
            (
                Guid.Parse("40000000-0000-0000-0000-000000000004"),
                "Makaron pełnoziarnisty z pieczonym łososiem",
                2m,
                "1. Łososia skrop oliwą, dopraw solą, pieprzem i cytryną, piecz 15 minut w 190°C.\n2. Ugotuj makaron al dente.\n3. Podziel łososia na kawałki, wymieszaj z makaronem i pokrojonymi pomidorami.",
                [
                    (Guid.Parse("30000000-0000-0000-0000-000000000014"), 170m),
                    (Guid.Parse("30000000-0000-0000-0000-000000000015"), 300m),
                    (Guid.Parse("30000000-0000-0000-0000-000000000009"), 15m),
                    (Guid.Parse("30000000-0000-0000-0000-000000000012"), 200m)
                ]
            ),
            (
                Guid.Parse("40000000-0000-0000-0000-000000000005"),
                "Twarożek wysokobiałkowy z pieczywem",
                1m,
                "1. Rozgnieć twaróg widelcem i wymieszaj ze skyrem do uzyskania kremowej konsystencji.\n2. Dodaj pokrojonego w drobną kostkę pomidora i paprykę, dopraw solą i pieprzem.\n3. Podawaj z dwoma kromkami chleba żytniego.",
                [
                    (Guid.Parse("30000000-0000-0000-0000-000000000008"), 150m),
                    (Guid.Parse("30000000-0000-0000-0000-000000000006"), 100m),
                    (Guid.Parse("30000000-0000-0000-0000-000000000010"), 70m),
                    (Guid.Parse("30000000-0000-0000-0000-000000000012"), 100m),
                    (Guid.Parse("30000000-0000-0000-0000-000000000013"), 60m)
                ]
            )
        };

        const string insertRecipeSql = """
            INSERT INTO "recipes" ("id", "userID", "name", "servingsCount", "instructions")
            VALUES (@id, @userId, @name, @servings, @instructions)
            ON CONFLICT ("id") DO NOTHING;
            """;

        const string insertIngredientSql = """
            INSERT INTO "recipeIngredients" ("id", "foodItemID", "recipeID", "ammountGrams")
            VALUES (@id, @foodId, @recipeId, @grams);
            """;

        foreach (var r in recipes)
        {
            await using (var cmd = new NpgsqlCommand(insertRecipeSql, conn, tx))
            {
                cmd.Parameters.AddWithValue("id", r.Id);
                cmd.Parameters.AddWithValue("userId", SystemCatalogUserId);
                cmd.Parameters.AddWithValue("name", r.Name);
                cmd.Parameters.AddWithValue("servings", r.Servings);
                cmd.Parameters.Add(DbHelpers.TextParam("instructions", r.Instructions));
                await cmd.ExecuteNonQueryAsync();
            }

            foreach (var ing in r.Ingredients)
            {
                await using var iCmd = new NpgsqlCommand(insertIngredientSql, conn, tx);
                iCmd.Parameters.AddWithValue("id", Guid.NewGuid());
                iCmd.Parameters.AddWithValue("foodId", ing.FoodId);
                iCmd.Parameters.AddWithValue("recipeId", r.Id);
                iCmd.Parameters.AddWithValue("grams", ing.Grams);
                await iCmd.ExecuteNonQueryAsync();
            }
        }

        var today = DateOnly.FromDateTime(DateTime.UtcNow);
        await DbHelpers.SaveNewActiveGoalAsync(
            conn,
            DemoUserId,
            targetCalories: 2450,
            targetProtein: 160m,
            targetCarbs: 280m,
            targetFats: 75m,
            targetWeight: 77m,
            goalType: "loseWeight",
            tx: tx
        );

        var weights = new (DateOnly Date, decimal Kg)[]
        {
            (today.AddDays(-14), 81.4m),
            (today.AddDays(-7), 80.7m),
            (today, 80.1m)
        };
        foreach (var w in weights)
        {
            await using var wCmd = new NpgsqlCommand(
                """INSERT INTO "weightLoss" ("id", "userID", "weightKG", "loggedAt") VALUES (@id, @u, @kg, @d);""",
                conn, tx);
            wCmd.Parameters.AddWithValue("id", Guid.NewGuid());
            wCmd.Parameters.AddWithValue("u", DemoUserId);
            wCmd.Parameters.AddWithValue("kg", w.Kg);
            wCmd.Parameters.AddWithValue("d", w.Date);
            await wCmd.ExecuteNonQueryAsync();
        }

        var demoFridge = new (Guid FoodId, decimal Grams, DateOnly? Expires)[]
        {
            (Guid.Parse("30000000-0000-0000-0000-000000000001"), 450m, today.AddDays(3)),
            (Guid.Parse("30000000-0000-0000-0000-000000000002"), 400m, null),
            (Guid.Parse("30000000-0000-0000-0000-000000000003"), 330m, today.AddDays(10)),
            (Guid.Parse("30000000-0000-0000-0000-000000000009"), 250m, null),
            (Guid.Parse("30000000-0000-0000-0000-000000000010"), 280m, today.AddDays(4)),
            (Guid.Parse("30000000-0000-0000-0000-000000000011"), 140m, today.AddDays(2)),
            (Guid.Parse("30000000-0000-0000-0000-000000000012"), 390m, today.AddDays(5)),
            (Guid.Parse("30000000-0000-0000-0000-000000000013"), 200m, today.AddDays(5))
        };

        foreach (var item in demoFridge)
        {
            await using var fCmd = new NpgsqlCommand(
                """
                INSERT INTO "fridgeItems" ("id", "userID", "foodItemID", "amountGrams", "expiresAt")
                VALUES (@id, @u, @f, @g, @exp);
                """,
                conn, tx);
            fCmd.Parameters.AddWithValue("id", Guid.NewGuid());
            fCmd.Parameters.AddWithValue("u", DemoUserId);
            fCmd.Parameters.AddWithValue("f", item.FoodId);
            fCmd.Parameters.AddWithValue("g", item.Grams);
            fCmd.Parameters.Add(DbHelpers.DateParam("exp", item.Expires));
            await fCmd.ExecuteNonQueryAsync();
        }

        var breakfastId = Guid.NewGuid();
        await using (var mCmd = new NpgsqlCommand(
            """
            INSERT INTO "meals" ("id", "userID", "mealDate", "mealType")
            VALUES (@id, @u, @d, CAST('breakfast' AS "mealType_t"));
            """,
            conn, tx))
        {
            mCmd.Parameters.AddWithValue("id", breakfastId);
            mCmd.Parameters.AddWithValue("u", DemoUserId);
            mCmd.Parameters.AddWithValue("d", today);
            await mCmd.ExecuteNonQueryAsync();
        }

        await using (var miCmd = new NpgsqlCommand(
            """
            INSERT INTO "mealItems" (
                "id", "foodItemID", "mealID", "recipeID", "servindUnitID",
                "quantity", "totalGrams", "caloriesSnapshot", "proteinSnapshot", "carbsSnapshot", "fatsSnapshot"
            )
            VALUES (@id, NULL, @mealId, @recipeId, NULL, 1, 525, 612.3, 34.8, 79.8, 18.2);
            """,
            conn, tx))
        {
            miCmd.Parameters.AddWithValue("id", Guid.NewGuid());
            miCmd.Parameters.AddWithValue("mealId", breakfastId);
            miCmd.Parameters.AddWithValue("recipeId", Guid.Parse("40000000-0000-0000-0000-000000000001"));
            await miCmd.ExecuteNonQueryAsync();
        }

        // Seed past 6 days of meals so the Stats chart displays real multi-day progress
        var historyDays = new (int Offset, decimal Kcal, decimal Prot, decimal Carbs, decimal Fats)[]
        {
            (-6, 2120m, 148m, 235m, 64m),
            (-5, 2390m, 162m, 260m, 71m),
            (-4, 1980m, 142m, 210m, 60m),
            (-3, 2240m, 156m, 245m, 68m),
            (-2, 2310m, 158m, 255m, 70m),
            (-1, 2180m, 151m, 240m, 66m)
        };

        foreach (var h in historyDays)
        {
            var mId = Guid.NewGuid();
            await using (var hMealCmd = new NpgsqlCommand(
                """
                INSERT INTO "meals" ("id", "userID", "mealDate", "mealType")
                VALUES (@id, @u, @d, CAST('lunch' AS "mealType_t"));
                """,
                conn, tx))
            {
                hMealCmd.Parameters.AddWithValue("id", mId);
                hMealCmd.Parameters.AddWithValue("u", DemoUserId);
                hMealCmd.Parameters.AddWithValue("d", today.AddDays(h.Offset));
                await hMealCmd.ExecuteNonQueryAsync();
            }

            await using var hItemCmd = new NpgsqlCommand(
                """
                INSERT INTO "mealItems" (
                    "id", "foodItemID", "mealID", "recipeID", "servindUnitID",
                    "quantity", "totalGrams", "caloriesSnapshot", "proteinSnapshot", "carbsSnapshot", "fatsSnapshot"
                )
                VALUES (@id, NULL, @mealId, @recipeId, NULL, 1, 510, @kcal, @p, @c, @f);
                """,
                conn, tx);
            hItemCmd.Parameters.AddWithValue("id", Guid.NewGuid());
            hItemCmd.Parameters.AddWithValue("mealId", mId);
            hItemCmd.Parameters.AddWithValue("recipeId", Guid.Parse("40000000-0000-0000-0000-000000000002"));
            hItemCmd.Parameters.AddWithValue("kcal", h.Kcal);
            hItemCmd.Parameters.AddWithValue("p", h.Prot);
            hItemCmd.Parameters.AddWithValue("c", h.Carbs);
            hItemCmd.Parameters.AddWithValue("f", h.Fats);
            await hItemCmd.ExecuteNonQueryAsync();
        }

        await tx.CommitAsync();
        logger.LogInformation("Starter data seeded successfully.");
    }
}
