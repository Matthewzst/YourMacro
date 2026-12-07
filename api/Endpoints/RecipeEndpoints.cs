using System.Security.Claims;
using LocalApi.Data;
using LocalApi.Models;
using LocalApi.Services;
using Npgsql;

namespace LocalApi.Endpoints;

public static class RecipeEndpoints
{
    public static void MapRecipeEndpoints(this IEndpointRouteBuilder app)
    {
        var group = app.MapGroup("/api/recipes").RequireAuthorization();

        group.MapGet("", async (ClaimsPrincipal principal, NpgsqlDataSource dataSource) =>
        {
            if (!principal.TryGetUserId(out var userId))
            {
                return Results.Unauthorized();
            }

            await using var conn = await dataSource.OpenConnectionAsync();
            var recipes = await GetRecipesForUserAsync(conn, userId);
            return Results.Ok(recipes);
        });

        group.MapPost("", async (
            CreateRecipeRequest request,
            ClaimsPrincipal principal,
            NpgsqlDataSource dataSource) =>
        {
            if (!principal.TryGetUserId(out var userId))
            {
                return Results.Unauthorized();
            }

            if (string.IsNullOrWhiteSpace(request.Name))
            {
                return Results.BadRequest(new { message = "Nazwa przepisu jest wymagana." });
            }

            var validIngredients = request.Ingredients?
                .Where(i => i.AmountGrams > 0)
                .ToList() ?? [];

            if (validIngredients.Count == 0)
            {
                return Results.BadRequest(new { message = "Dodaj co najmniej jeden składnik z gramaturą większą od zera." });
            }

            var servings = request.ServingsCount > 0 ? request.ServingsCount : 1m;
            var recipeId = Guid.NewGuid();

            await using var conn = await dataSource.OpenConnectionAsync();
            await using var tx = await conn.BeginTransactionAsync();

            const string insertRecipeSql = """
                INSERT INTO "recipes" ("id", "userID", "name", "servingsCount", "instructions")
                VALUES (@id, @userId, @name, @servings, @instructions);
                """;

            await using (var cmd = new NpgsqlCommand(insertRecipeSql, conn, tx))
            {
                cmd.Parameters.AddWithValue("id", recipeId);
                cmd.Parameters.AddWithValue("userId", userId);
                cmd.Parameters.AddWithValue("name", request.Name.Trim());
                cmd.Parameters.AddWithValue("servings", Math.Round(servings, 2));
                cmd.Parameters.Add(DbHelpers.TextParam("instructions", request.Instructions));
                await cmd.ExecuteNonQueryAsync();
            }

            const string insertIngSql = """
                INSERT INTO "recipeIngredients" ("id", "foodItemID", "recipeID", "ammountGrams")
                VALUES (@id, @foodId, @recipeId, @grams);
                """;

            foreach (var ing in validIngredients)
            {
                await using var iCmd = new NpgsqlCommand(insertIngSql, conn, tx);
                iCmd.Parameters.AddWithValue("id", Guid.NewGuid());
                iCmd.Parameters.AddWithValue("foodId", ing.FoodItemId);
                iCmd.Parameters.AddWithValue("recipeId", recipeId);
                iCmd.Parameters.AddWithValue("grams", Math.Round(ing.AmountGrams, 2));
                await iCmd.ExecuteNonQueryAsync();
            }

            await tx.CommitAsync();

            var recipes = await GetRecipesForUserAsync(conn, userId, recipeId);
            return Results.Ok(recipes.First());
        });

        group.MapDelete("/{id:guid}", async (
            Guid id,
            ClaimsPrincipal principal,
            NpgsqlDataSource dataSource) =>
        {
            if (!principal.TryGetUserId(out var userId))
            {
                return Results.Unauthorized();
            }

            await using var conn = await dataSource.OpenConnectionAsync();
            await using var cmd = new NpgsqlCommand(
                """DELETE FROM "recipes" WHERE "id" = @id AND "userID" = @userId;""",
                conn);
            cmd.Parameters.AddWithValue("id", id);
            cmd.Parameters.AddWithValue("userId", userId);
            var affected = await cmd.ExecuteNonQueryAsync();

            return affected > 0
                ? Results.Ok(new { message = "Przepis został usunięty." })
                : Results.NotFound(new { message = "Nie można usunąć tego przepisu." });
        });

        group.MapPost("/{id:guid}/cook", async (
            Guid id,
            CookRecipeRequest request,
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

            var servingsToLog = request.Servings > 0 ? request.Servings : 1m;
            var date = request.MealDate ?? DateOnly.FromDateTime(DateTime.UtcNow);

            await using var conn = await dataSource.OpenConnectionAsync();
            var matched = await GetRecipesForUserAsync(conn, userId, id);
            var recipe = matched.FirstOrDefault();
            if (recipe == null)
            {
                return Results.NotFound(new { message = "Nie znaleziono przepisu." });
            }

            var ratio = servingsToLog / Math.Max(0.1m, recipe.ServingsCount);
            var totalGrams = Math.Round(recipe.Ingredients.Sum(i => i.AmountGrams) * ratio, 2);
            var kcal = Math.Round(recipe.TotalCalories * ratio, 2);
            var protein = Math.Round(recipe.TotalProtein * ratio, 2);
            var carbs = Math.Round(recipe.TotalCarbs * ratio, 2);
            var fats = Math.Round(recipe.TotalFats * ratio, 2);

            await using var tx = await conn.BeginTransactionAsync();

            var mealId = await MealEndpoints.FindOrCreateMealAsync(conn, tx, userId, date, request.MealType);
            var mealItemId = Guid.NewGuid();

            const string insertMealItemSql = """
                INSERT INTO "mealItems" (
                    "id", "foodItemID", "mealID", "recipeID", "servindUnitID",
                    "quantity", "totalGrams", "caloriesSnapshot", "proteinSnapshot", "carbsSnapshot", "fatsSnapshot"
                )
                VALUES (
                    @id, NULL, @mealId, @recipeId, NULL,
                    @qty, @totalGrams, @kcal, @p, @c, @f
                );
                """;

            await using (var mCmd = new NpgsqlCommand(insertMealItemSql, conn, tx))
            {
                mCmd.Parameters.AddWithValue("id", mealItemId);
                mCmd.Parameters.AddWithValue("mealId", mealId);
                mCmd.Parameters.AddWithValue("recipeId", recipe.Id);
                mCmd.Parameters.AddWithValue("qty", Math.Round(servingsToLog, 2));
                mCmd.Parameters.AddWithValue("totalGrams", totalGrams);
                mCmd.Parameters.AddWithValue("kcal", kcal);
                mCmd.Parameters.AddWithValue("p", protein);
                mCmd.Parameters.AddWithValue("c", carbs);
                mCmd.Parameters.AddWithValue("f", fats);
                await mCmd.ExecuteNonQueryAsync();
            }

            if (request.DeductFromFridge)
            {
                foreach (var ing in recipe.Ingredients)
                {
                    var needed = Math.Round(ing.AmountGrams * ratio, 2);
                    if (needed <= 0) continue;

                    var fridgeRows = new List<(Guid FridgeId, decimal Grams)>();
                    await using (var fCmd = new NpgsqlCommand(
                        """
                        SELECT "id", "amountGrams"
                        FROM "fridgeItems"
                        WHERE "userID" = @userId AND "foodItemID" = @foodId
                        ORDER BY "expiresAt" ASC NULLS LAST, "updatedAt" ASC;
                        """,
                        conn, tx))
                    {
                        fCmd.Parameters.AddWithValue("userId", userId);
                        fCmd.Parameters.AddWithValue("foodId", ing.FoodItemId);
                        await using var reader = await fCmd.ExecuteReaderAsync();
                        while (await reader.ReadAsync())
                        {
                            fridgeRows.Add((reader.GetGuid(0), reader.GetDecimal(1)));
                        }
                    }

                    var remainingToDeduct = needed;
                    foreach (var row in fridgeRows)
                    {
                        if (remainingToDeduct <= 0) break;

                        if (row.Grams <= remainingToDeduct + 0.01m)
                        {
                            remainingToDeduct -= row.Grams;
                            await using var delCmd = new NpgsqlCommand(
                                """DELETE FROM "fridgeItems" WHERE "id" = @id;""",
                                conn, tx);
                            delCmd.Parameters.AddWithValue("id", row.FridgeId);
                            await delCmd.ExecuteNonQueryAsync();
                        }
                        else
                        {
                            var left = Math.Round(row.Grams - remainingToDeduct, 2);
                            remainingToDeduct = 0;
                            await using var updCmd = new NpgsqlCommand(
                                """UPDATE "fridgeItems" SET "amountGrams" = @left, "updatedAt" = now() WHERE "id" = @id;""",
                                conn, tx);
                            updCmd.Parameters.AddWithValue("id", row.FridgeId);
                            updCmd.Parameters.AddWithValue("left", left);
                            await updCmd.ExecuteNonQueryAsync();
                        }
                    }
                }
            }

            await tx.CommitAsync();

            return Results.Ok(new
            {
                mealItemId,
                message = request.DeductFromFridge
                    ? "Dodano przepis do posiłków i zaktualizowano stan lodówki."
                    : "Dodano przepis do dzisiejszych posiłków."
            });
        });
    }

    public static async Task<List<RecipeDto>> GetRecipesForUserAsync(
        NpgsqlConnection conn,
        Guid userId,
        Guid? singleRecipeId = null)
    {
        var fridgeTotals = new Dictionary<Guid, decimal>();
        await using (var fCmd = new NpgsqlCommand(
            """
            SELECT "foodItemID", COALESCE(SUM("amountGrams"), 0)
            FROM "fridgeItems"
            WHERE "userID" = @userId
            GROUP BY "foodItemID";
            """,
            conn))
        {
            fCmd.Parameters.AddWithValue("userId", userId);
            await using var fReader = await fCmd.ExecuteReaderAsync();
            while (await fReader.ReadAsync())
            {
                fridgeTotals[fReader.GetGuid(0)] = fReader.GetDecimal(1);
            }
        }

        var recipeSql = singleRecipeId.HasValue
            ? """
              SELECT "id", "userID", "name", "servingsCount", "instructions"
              FROM "recipes"
              WHERE "id" = @recipeId AND ("userID" = @userId OR "userID" = @catalogId);
              """
            : """
              SELECT "id", "userID", "name", "servingsCount", "instructions"
              FROM "recipes"
              WHERE "userID" = @userId OR "userID" = @catalogId
              ORDER BY ("userID" = @userId) DESC, "name" ASC;
              """;

        var rawRecipes = new List<(Guid Id, Guid OwnerId, string Name, decimal Servings, string? Instructions)>();
        await using (var rCmd = new NpgsqlCommand(recipeSql, conn))
        {
            rCmd.Parameters.AddWithValue("userId", userId);
            rCmd.Parameters.AddWithValue("catalogId", DatabaseInitializer.SystemCatalogUserId);
            if (singleRecipeId.HasValue)
            {
                rCmd.Parameters.AddWithValue("recipeId", singleRecipeId.Value);
            }

            await using var rReader = await rCmd.ExecuteReaderAsync();
            while (await rReader.ReadAsync())
            {
                rawRecipes.Add((
                    Id: rReader.GetGuid(0),
                    OwnerId: rReader.GetGuid(1),
                    Name: rReader.GetString(2),
                    Servings: rReader.GetDecimal(3),
                    Instructions: rReader.IsDBNull(4) ? null : rReader.GetString(4)
                ));
            }
        }

        if (rawRecipes.Count == 0)
        {
            return [];
        }

        var recipeIds = rawRecipes.Select(r => r.Id).ToArray();
        const string ingSql = """
            SELECT
                ri."id",
                ri."recipeID",
                ri."foodItemID",
                f."name",
                ri."ammountGrams",
                f."caloriesPer100g",
                f."proteinPer100g",
                f."carbsPer100g",
                f."fatsPer100g"
            FROM "recipeIngredients" ri
            JOIN "foodItems" f ON f."id" = ri."foodItemID"
            WHERE ri."recipeID" = ANY(@ids)
            ORDER BY ri."ammountGrams" DESC;
            """;

        var ingredientsByRecipe = new Dictionary<Guid, List<RecipeIngredientDto>>();
        await using (var iCmd = new NpgsqlCommand(ingSql, conn))
        {
            iCmd.Parameters.AddWithValue("ids", recipeIds);
            await using var iReader = await iCmd.ExecuteReaderAsync();
            while (await iReader.ReadAsync())
            {
                var ingId = iReader.GetGuid(0);
                var recId = iReader.GetGuid(1);
                var foodId = iReader.GetGuid(2);
                var foodName = iReader.GetString(3);
                var grams = iReader.GetDecimal(4);
                var kcal100 = iReader.GetDecimal(5);
                var p100 = iReader.GetDecimal(6);
                var c100 = iReader.GetDecimal(7);
                var f100 = iReader.GetDecimal(8);

                var factor = grams / 100m;
                var inFridge = fridgeTotals.GetValueOrDefault(foodId, 0m);

                if (!ingredientsByRecipe.TryGetValue(recId, out var list))
                {
                    list = [];
                    ingredientsByRecipe[recId] = list;
                }

                list.Add(new RecipeIngredientDto(
                    Id: ingId,
                    FoodItemId: foodId,
                    FoodName: foodName,
                    AmountGrams: grams,
                    AvailableInFridgeGrams: inFridge,
                    Calories: Math.Round(kcal100 * factor, 1),
                    Protein: Math.Round(p100 * factor, 1),
                    Carbs: Math.Round(c100 * factor, 1),
                    Fats: Math.Round(f100 * factor, 1)
                ));
            }
        }

        var result = new List<RecipeDto>();
        foreach (var r in rawRecipes)
        {
            var ingredients = ingredientsByRecipe.GetValueOrDefault(r.Id, []);
            var servings = Math.Max(0.1m, r.Servings);

            var totalKcal = Math.Round(ingredients.Sum(i => i.Calories), 1);
            var totalP = Math.Round(ingredients.Sum(i => i.Protein), 1);
            var totalC = Math.Round(ingredients.Sum(i => i.Carbs), 1);
            var totalF = Math.Round(ingredients.Sum(i => i.Fats), 1);

            var missing = new List<MissingIngredientDto>();
            var availableCount = 0;

            foreach (var ing in ingredients)
            {
                // Compare per 1 serving so multi-serving recipes match realistically when cooking 1 portion
                var requiredForOneServing = Math.Round(ing.AmountGrams / servings, 1);
                if (ing.AvailableInFridgeGrams + 0.1m >= requiredForOneServing)
                {
                    availableCount++;
                }
                else
                {
                    missing.Add(new MissingIngredientDto(
                        FoodItemId: ing.FoodItemId,
                        FoodName: ing.FoodName,
                        RequiredGrams: requiredForOneServing,
                        AvailableGrams: ing.AvailableInFridgeGrams,
                        MissingGrams: Math.Round(requiredForOneServing - ing.AvailableInFridgeGrams, 1)
                    ));
                }
            }

            var totalCount = ingredients.Count;
            var matchPercent = totalCount == 0
                ? 100
                : (int)Math.Round((double)availableCount * 100.0 / totalCount);

            result.Add(new RecipeDto(
                Id: r.Id,
                UserId: r.OwnerId,
                IsOwn: r.OwnerId == userId,
                Name: r.Name,
                ServingsCount: r.Servings,
                Instructions: r.Instructions,
                TotalCalories: totalKcal,
                TotalProtein: totalP,
                TotalCarbs: totalC,
                TotalFats: totalF,
                CaloriesPerServing: Math.Round(totalKcal / servings, 1),
                ProteinPerServing: Math.Round(totalP / servings, 1),
                CarbsPerServing: Math.Round(totalC / servings, 1),
                FatsPerServing: Math.Round(totalF / servings, 1),
                AvailableIngredientsCount: availableCount,
                TotalIngredientsCount: totalCount,
                FridgeMatchPercent: matchPercent,
                CanCookFromFridge: totalCount > 0 && missing.Count == 0,
                Ingredients: ingredients,
                MissingIngredients: missing
            ));
        }

        return singleRecipeId.HasValue
            ? result
            : result
                .OrderByDescending(r => r.CanCookFromFridge)
                .ThenByDescending(r => r.FridgeMatchPercent)
                .ThenBy(r => r.Name)
                .ToList();
    }
}
