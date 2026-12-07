using System.Security.Claims;
using LocalApi.Data;
using LocalApi.Models;
using LocalApi.Services;
using Npgsql;

namespace LocalApi.Endpoints;

public static class MealEndpoints
{
    private static readonly string[] OrderedMealTypes = ["breakfast", "lunch", "dinner", "snack"];

    public static void MapMealEndpoints(this IEndpointRouteBuilder app)
    {
        var group = app.MapGroup("/api/meals").RequireAuthorization();

        group.MapGet("/daily", async (
            string? date,
            ClaimsPrincipal principal,
            NpgsqlDataSource dataSource) =>
        {
            if (!principal.TryGetUserId(out var userId))
            {
                return Results.Unauthorized();
            }

            var targetDate = DateOnly.TryParse(date, out var parsed)
                ? parsed
                : DateOnly.FromDateTime(DateTime.UtcNow);

            await using var conn = await dataSource.OpenConnectionAsync();
            var summary = await BuildDailyResponseAsync(conn, userId, targetDate);
            return Results.Ok(summary);
        });

        group.MapPost("/items", async (
            AddMealItemRequest request,
            ClaimsPrincipal principal,
            NpgsqlDataSource dataSource) =>
        {
            if (!principal.TryGetUserId(out var userId))
            {
                return Results.Unauthorized();
            }

            if (!MacroCalculator.ValidMealTypes.Contains(request.MealType))
            {
                return Results.BadRequest(new { message = "Nieprawidłowy typ posiłku." });
            }

            if (request.Quantity <= 0)
            {
                return Results.BadRequest(new { message = "Ilość musi być większa od zera." });
            }

            if (request.FoodItemId == null && request.RecipeId == null)
            {
                return Results.BadRequest(new { message = "Wybierz produkt lub przepis." });
            }

            var mealDate = request.MealDate ?? DateOnly.FromDateTime(DateTime.UtcNow);
            await using var conn = await dataSource.OpenConnectionAsync();

            decimal totalGrams;
            decimal kcal;
            decimal protein;
            decimal carbs;
            decimal fats;
            decimal quantityToStore = Math.Round(request.Quantity, 2);

            if (request.FoodItemId.HasValue)
            {
                const string foodSql = """
                    SELECT "caloriesPer100g", "proteinPer100g", "carbsPer100g", "fatsPer100g"
                    FROM "foodItems"
                    WHERE "id" = @id;
                    """;

                decimal kcal100, p100, c100, f100;
                await using (var fCmd = new NpgsqlCommand(foodSql, conn))
                {
                    fCmd.Parameters.AddWithValue("id", request.FoodItemId.Value);
                    await using var reader = await fCmd.ExecuteReaderAsync();
                    if (!await reader.ReadAsync())
                    {
                        return Results.NotFound(new { message = "Nie znaleziono produktu." });
                    }
                    kcal100 = reader.GetDecimal(0);
                    p100 = reader.GetDecimal(1);
                    c100 = reader.GetDecimal(2);
                    f100 = reader.GetDecimal(3);
                }

                if (request.ServingUnitId.HasValue)
                {
                    await using var uCmd = new NpgsqlCommand(
                        """SELECT "gramsEquivalent" FROM "foodServingUnits" WHERE "id" = @uId AND "foodItemID" = @fId;""",
                        conn);
                    uCmd.Parameters.AddWithValue("uId", request.ServingUnitId.Value);
                    uCmd.Parameters.AddWithValue("fId", request.FoodItemId.Value);
                    var gramsEqObj = await uCmd.ExecuteScalarAsync();
                    if (gramsEqObj is not decimal gramsEq || gramsEq <= 0)
                    {
                        return Results.BadRequest(new { message = "Nieprawidłowa jednostka miary dla tego produktu." });
                    }
                    totalGrams = Math.Round(request.Quantity * gramsEq, 2);
                }
                else
                {
                    // Quantity directly represents grams when no serving unit is chosen
                    totalGrams = Math.Round(request.GramsOverride ?? request.Quantity, 2);
                }

                var factor = totalGrams / 100m;
                kcal = Math.Round(kcal100 * factor, 2);
                protein = Math.Round(p100 * factor, 2);
                carbs = Math.Round(c100 * factor, 2);
                fats = Math.Round(f100 * factor, 2);
            }
            else
            {
                var recipes = await RecipeEndpoints.GetRecipesForUserAsync(conn, userId, request.RecipeId!.Value);
                var recipe = recipes.FirstOrDefault();
                if (recipe == null)
                {
                    return Results.NotFound(new { message = "Nie znaleziono przepisu." });
                }

                var ratio = request.Quantity / Math.Max(0.1m, recipe.ServingsCount);
                totalGrams = Math.Round(recipe.Ingredients.Sum(i => i.AmountGrams) * ratio, 2);
                kcal = Math.Round(recipe.TotalCalories * ratio, 2);
                protein = Math.Round(recipe.TotalProtein * ratio, 2);
                carbs = Math.Round(recipe.TotalCarbs * ratio, 2);
                fats = Math.Round(recipe.TotalFats * ratio, 2);
            }

            await using var tx = await conn.BeginTransactionAsync();
            var mealId = await FindOrCreateMealAsync(conn, tx, userId, mealDate, request.MealType);
            var itemId = Guid.NewGuid();

            const string insertItemSql = """
                INSERT INTO "mealItems" (
                    "id", "foodItemID", "mealID", "recipeID", "servindUnitID",
                    "quantity", "totalGrams", "caloriesSnapshot", "proteinSnapshot", "carbsSnapshot", "fatsSnapshot"
                )
                VALUES (
                    @id, @foodId, @mealId, @recipeId, @unitId,
                    @qty, @totalGrams, @kcal, @p, @c, @f
                );
                """;

            await using (var cmd = new NpgsqlCommand(insertItemSql, conn, tx))
            {
                cmd.Parameters.AddWithValue("id", itemId);
                cmd.Parameters.Add(DbHelpers.UuidParam("foodId", request.FoodItemId));
                cmd.Parameters.AddWithValue("mealId", mealId);
                cmd.Parameters.Add(DbHelpers.UuidParam("recipeId", request.RecipeId));
                cmd.Parameters.Add(DbHelpers.UuidParam("unitId", request.ServingUnitId));
                cmd.Parameters.AddWithValue("qty", quantityToStore);
                cmd.Parameters.AddWithValue("totalGrams", totalGrams);
                cmd.Parameters.AddWithValue("kcal", kcal);
                cmd.Parameters.AddWithValue("p", protein);
                cmd.Parameters.AddWithValue("c", carbs);
                cmd.Parameters.AddWithValue("f", fats);
                await cmd.ExecuteNonQueryAsync();
            }

            await tx.CommitAsync();

            var summary = await BuildDailyResponseAsync(conn, userId, mealDate);
            return Results.Ok(summary);
        });

        group.MapDelete("/items/{id:guid}", async (
            Guid id,
            ClaimsPrincipal principal,
            NpgsqlDataSource dataSource) =>
        {
            if (!principal.TryGetUserId(out var userId))
            {
                return Results.Unauthorized();
            }

            await using var conn = await dataSource.OpenConnectionAsync();

            const string deleteSql = """
                DELETE FROM "mealItems" mi
                USING "meals" m
                WHERE mi."id" = @id
                  AND mi."mealID" = m."id"
                  AND m."userID" = @userId
                RETURNING m."id", m."mealDate";
                """;

            Guid? mealId = null;
            DateOnly? mealDate = null;

            await using (var cmd = new NpgsqlCommand(deleteSql, conn))
            {
                cmd.Parameters.AddWithValue("id", id);
                cmd.Parameters.AddWithValue("userId", userId);
                await using var reader = await cmd.ExecuteReaderAsync();
                if (await reader.ReadAsync())
                {
                    mealId = reader.GetGuid(0);
                    mealDate = reader.GetFieldValue<DateOnly>(1);
                }
            }

            if (!mealId.HasValue || !mealDate.HasValue)
            {
                return Results.NotFound(new { message = "Nie znaleziono pozycji posiłku." });
            }

            // Cleanup empty meal header
            await using (var cleanCmd = new NpgsqlCommand(
                """
                DELETE FROM "meals" m
                WHERE m."id" = @mealId
                  AND NOT EXISTS (SELECT 1 FROM "mealItems" mi WHERE mi."mealID" = m."id");
                """,
                conn))
            {
                cleanCmd.Parameters.AddWithValue("mealId", mealId.Value);
                await cleanCmd.ExecuteNonQueryAsync();
            }

            var summary = await BuildDailyResponseAsync(conn, userId, mealDate.Value);
            return Results.Ok(summary);
        });

        group.MapGet("/stats", async (
            string? period,
            ClaimsPrincipal principal,
            NpgsqlDataSource dataSource) =>
        {
            if (!principal.TryGetUserId(out var userId))
            {
                return Results.Unauthorized();
            }

            var normalizedPeriod = period?.Trim().ToLowerInvariant() switch
            {
                "month" => "month",
                "year" => "year",
                _ => "week"
            };

            var today = DateOnly.FromDateTime(DateTime.UtcNow);
            var daysBack = normalizedPeriod switch
            {
                "month" => 29,
                "year" => 364,
                _ => 6
            };
            var startDate = today.AddDays(-daysBack);

            await using var conn = await dataSource.OpenConnectionAsync();

            var goal = await DbHelpers.GetActiveGoalAsync(conn, userId, today);
            var targetCalories = goal?.TargetCalories ?? 2200;
            var targetProtein = goal?.TargetProtein ?? 140m;
            var targetWeight = goal?.TargetWeight;

            var dailyMap = new Dictionary<DateOnly, (decimal Calories, decimal Protein)>();
            const string statsSql = """
                SELECT
                    m."mealDate",
                    COALESCE(SUM(mi."caloriesSnapshot"), 0) AS "kcal",
                    COALESCE(SUM(mi."proteinSnapshot"), 0) AS "protein"
                FROM "meals" m
                JOIN "mealItems" mi ON mi."mealID" = m."id"
                WHERE m."userID" = @userId
                  AND m."mealDate" >= @startDate
                  AND m."mealDate" <= @endDate
                GROUP BY m."mealDate"
                ORDER BY m."mealDate" ASC;
                """;

            await using (var cmd = new NpgsqlCommand(statsSql, conn))
            {
                cmd.Parameters.AddWithValue("userId", userId);
                cmd.Parameters.AddWithValue("startDate", startDate);
                cmd.Parameters.AddWithValue("endDate", today);
                await using var reader = await cmd.ExecuteReaderAsync();
                while (await reader.ReadAsync())
                {
                    var d = reader.GetFieldValue<DateOnly>(0);
                    dailyMap[d] = (reader.GetDecimal(1), reader.GetDecimal(2));
                }
            }

            var points = new List<CalorieStatPointDto>();
            var polishDays = new[] { "Nd", "Pn", "Wt", "Śr", "Cz", "Pt", "Sb" };
            var polishMonths = new[] { "Sty", "Lut", "Mar", "Kwi", "Maj", "Cze", "Lip", "Sie", "Wrz", "Paź", "Lis", "Gru" };

            if (normalizedPeriod == "year")
            {
                for (var i = 11; i >= 0; i--)
                {
                    var refMonth = today.AddMonths(-i);
                    var monthEntries = dailyMap
                        .Where(kv => kv.Key.Year == refMonth.Year && kv.Key.Month == refMonth.Month)
                        .Select(kv => kv.Value)
                        .ToList();

                    var avgKcal = monthEntries.Count > 0
                        ? Math.Round(monthEntries.Average(x => x.Calories), 1)
                        : 0m;
                    var avgProt = monthEntries.Count > 0
                        ? Math.Round(monthEntries.Average(x => x.Protein), 1)
                        : 0m;

                    points.Add(new CalorieStatPointDto(
                        Label: polishMonths[refMonth.Month - 1],
                        Date: new DateOnly(refMonth.Year, refMonth.Month, 1),
                        Calories: avgKcal,
                        Protein: avgProt
                    ));
                }
            }
            else
            {
                var totalSpan = daysBack + 1;
                for (var i = 0; i < totalSpan; i++)
                {
                    var d = startDate.AddDays(i);
                    var entry = dailyMap.TryGetValue(d, out var found)
                        ? found
                        : (Calories: 0m, Protein: 0m);
                    var label = normalizedPeriod == "week"
                        ? polishDays[(int)d.DayOfWeek]
                        : d.Day.ToString();

                    points.Add(new CalorieStatPointDto(
                        Label: label,
                        Date: d,
                        Calories: Math.Round(entry.Calories, 1),
                        Protein: Math.Round(entry.Protein, 1)
                    ));
                }
            }

            var loggedDays = dailyMap.Values.Where(v => v.Calories > 0m).ToList();
            var avgCalories = loggedDays.Count > 0
                ? (int)Math.Round(loggedDays.Average(v => v.Calories))
                : 0;
            var avgProtein = loggedDays.Count > 0
                ? Math.Round(loggedDays.Average(v => v.Protein), 1)
                : 0m;

            var lowerBound = targetCalories * 0.80m;
            var upperBound = targetCalories * 1.12m;
            var daysInGoal = dailyMap.Values.Count(v => v.Calories >= lowerBound && v.Calories <= upperBound);
            var totalDays = normalizedPeriod == "week" ? 7 : (normalizedPeriod == "month" ? 30 : Math.Max(1, loggedDays.Count));

            var weightsDesc = await DbHelpers.GetWeightHistoryAsync(conn, userId, limit: 30);
            var weightsAsc = weightsDesc.OrderBy(w => w.LoggedAt).ToList();
            var currentWeight = weightsAsc.Count > 0 ? weightsAsc[^1].WeightKg : (decimal?)null;
            var startWeight = weightsAsc.Count > 0 ? weightsAsc[0].WeightKg : (decimal?)null;
            var weightDelta = currentWeight.HasValue && startWeight.HasValue
                ? Math.Round(currentWeight.Value - startWeight.Value, 1)
                : (decimal?)null;

            return Results.Ok(new StatsResponse(
                Period: normalizedPeriod,
                StartDate: startDate,
                EndDate: today,
                TargetCalories: targetCalories,
                TargetProtein: targetProtein,
                TargetWeight: targetWeight,
                AverageCalories: avgCalories,
                AverageProtein: avgProtein,
                DaysInGoal: daysInGoal,
                TotalDays: totalDays,
                CurrentWeightKg: currentWeight,
                StartWeightKg: startWeight,
                WeightDeltaKg: weightDelta,
                CaloriePoints: points,
                WeightPoints: weightsAsc
            ));
        });
    }

    public static async Task<Guid> FindOrCreateMealAsync(
        NpgsqlConnection conn,
        NpgsqlTransaction tx,
        Guid userId,
        DateOnly mealDate,
        string mealType)
    {
        const string findSql = """
            SELECT "id"
            FROM "meals"
            WHERE "userID" = @userId
              AND "mealDate" = @date
              AND "mealType" = CAST(@mealType AS "mealType_t")
            ORDER BY "createdAt" ASC
            LIMIT 1;
            """;

        await using (var findCmd = new NpgsqlCommand(findSql, conn, tx))
        {
            findCmd.Parameters.AddWithValue("userId", userId);
            findCmd.Parameters.AddWithValue("date", mealDate);
            findCmd.Parameters.AddWithValue("mealType", mealType);
            var found = await findCmd.ExecuteScalarAsync();
            if (found is Guid existingId)
            {
                return existingId;
            }
        }

        var newMealId = Guid.NewGuid();
        const string insertSql = """
            INSERT INTO "meals" ("id", "userID", "mealDate", "mealType")
            VALUES (@id, @userId, @date, CAST(@mealType AS "mealType_t"));
            """;

        await using var insertCmd = new NpgsqlCommand(insertSql, conn, tx);
        insertCmd.Parameters.AddWithValue("id", newMealId);
        insertCmd.Parameters.AddWithValue("userId", userId);
        insertCmd.Parameters.AddWithValue("date", mealDate);
        insertCmd.Parameters.AddWithValue("mealType", mealType);
        await insertCmd.ExecuteNonQueryAsync();
        return newMealId;
    }

    private static async Task<DailyMealsResponse> BuildDailyResponseAsync(
        NpgsqlConnection conn,
        Guid userId,
        DateOnly date)
    {
        var goal = await DbHelpers.GetActiveGoalAsync(conn, userId, date)
                   ?? new UserGoalDto(
                       Id: Guid.Empty,
                       TargetCalories: 2200,
                       TargetProtein: 140m,
                       TargetCarbs: 250m,
                       TargetFats: 70m,
                       TargetWeight: null,
                       GoalType: "maintain",
                       ValidFrom: date,
                       ValidTo: null);

        var mealIdsByType = new Dictionary<string, Guid>();
        await using (var mCmd = new NpgsqlCommand(
            """
            SELECT "id", "mealType"::text
            FROM "meals"
            WHERE "userID" = @userId AND "mealDate" = @date;
            """,
            conn))
        {
            mCmd.Parameters.AddWithValue("userId", userId);
            mCmd.Parameters.AddWithValue("date", date);
            await using var reader = await mCmd.ExecuteReaderAsync();
            while (await reader.ReadAsync())
            {
                var mId = reader.GetGuid(0);
                var mType = reader.GetString(1);
                mealIdsByType.TryAdd(mType, mId);
            }
        }

        var itemsByType = OrderedMealTypes.ToDictionary(t => t, _ => new List<MealItemDto>());

        const string itemsSql = """
            SELECT
                mi."id",
                m."mealType"::text,
                mi."foodItemID",
                mi."recipeID",
                mi."servindUnitID",
                COALESCE(f."name", r."name", 'Produkt') AS "displayName",
                su."unitName",
                mi."quantity",
                mi."totalGrams",
                mi."caloriesSnapshot",
                mi."proteinSnapshot",
                mi."carbsSnapshot",
                mi."fatsSnapshot"
            FROM "mealItems" mi
            JOIN "meals" m ON m."id" = mi."mealID"
            LEFT JOIN "foodItems" f ON f."id" = mi."foodItemID"
            LEFT JOIN "recipes" r ON r."id" = mi."recipeID"
            LEFT JOIN "foodServingUnits" su ON su."id" = mi."servindUnitID"
            WHERE m."userID" = @userId AND m."mealDate" = @date
            ORDER BY m."createdAt" ASC, mi."id" ASC;
            """;

        await using (var iCmd = new NpgsqlCommand(itemsSql, conn))
        {
            iCmd.Parameters.AddWithValue("userId", userId);
            iCmd.Parameters.AddWithValue("date", date);
            await using var reader = await iCmd.ExecuteReaderAsync();
            while (await reader.ReadAsync())
            {
                var itemId = reader.GetGuid(0);
                var mealType = reader.GetString(1);
                var foodId = reader.IsDBNull(2) ? (Guid?)null : reader.GetGuid(2);
                var recipeId = reader.IsDBNull(3) ? (Guid?)null : reader.GetGuid(3);
                var unitId = reader.IsDBNull(4) ? (Guid?)null : reader.GetGuid(4);
                var name = reader.GetString(5);
                var unitName = reader.IsDBNull(6)
                    ? (recipeId.HasValue ? "porcja" : "g")
                    : reader.GetString(6);

                if (!itemsByType.TryGetValue(mealType, out var bucket))
                {
                    bucket = [];
                    itemsByType[mealType] = bucket;
                }

                bucket.Add(new MealItemDto(
                    Id: itemId,
                    FoodItemId: foodId,
                    RecipeId: recipeId,
                    ServingUnitId: unitId,
                    Name: name,
                    UnitName: unitName,
                    Quantity: reader.GetDecimal(7),
                    TotalGrams: reader.GetDecimal(8),
                    Calories: reader.GetDecimal(9),
                    Protein: reader.GetDecimal(10),
                    Carbs: reader.GetDecimal(11),
                    Fats: reader.GetDecimal(12)
                ));
            }
        }

        var groups = OrderedMealTypes.Select(type =>
        {
            var list = itemsByType[type];
            var totals = new MacroTotalsDto(
                Calories: Math.Round(list.Sum(x => x.Calories), 1),
                Protein: Math.Round(list.Sum(x => x.Protein), 1),
                Carbs: Math.Round(list.Sum(x => x.Carbs), 1),
                Fats: Math.Round(list.Sum(x => x.Fats), 1)
            );
            return new MealGroupDto(
                MealId: mealIdsByType.TryGetValue(type, out var id) ? id : null,
                MealType: type,
                Totals: totals,
                Items: list
            );
        }).ToList();

        var dayTotals = new MacroTotalsDto(
            Calories: Math.Round(groups.Sum(g => g.Totals.Calories), 1),
            Protein: Math.Round(groups.Sum(g => g.Totals.Protein), 1),
            Carbs: Math.Round(groups.Sum(g => g.Totals.Carbs), 1),
            Fats: Math.Round(groups.Sum(g => g.Totals.Fats), 1)
        );

        return new DailyMealsResponse(date, goal, dayTotals, groups);
    }
}
