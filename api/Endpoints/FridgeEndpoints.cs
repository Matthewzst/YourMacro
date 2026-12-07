using System.Security.Claims;
using LocalApi.Data;
using LocalApi.Models;
using LocalApi.Services;
using Npgsql;

namespace LocalApi.Endpoints;

public static class FridgeEndpoints
{
    public static void MapFridgeEndpoints(this IEndpointRouteBuilder app)
    {
        var group = app.MapGroup("/api/fridge").RequireAuthorization();

        group.MapGet("", async (ClaimsPrincipal principal, NpgsqlDataSource dataSource) =>
        {
            if (!principal.TryGetUserId(out var userId))
            {
                return Results.Unauthorized();
            }

            await using var conn = await dataSource.OpenConnectionAsync();
            var items = await GetFridgeItemsAsync(conn, userId);
            return Results.Ok(items);
        });

        group.MapPost("", async (
            UpsertFridgeItemRequest request,
            ClaimsPrincipal principal,
            NpgsqlDataSource dataSource) =>
        {
            if (!principal.TryGetUserId(out var userId))
            {
                return Results.Unauthorized();
            }

            if (request.AmountGrams <= 0)
            {
                return Results.BadRequest(new { message = "Ilość w gramach musi być większa od zera." });
            }

            await using var conn = await dataSource.OpenConnectionAsync();

            // Verify food exists
            await using (var foodCmd = new NpgsqlCommand("""SELECT 1 FROM "foodItems" WHERE "id" = @id;""", conn))
            {
                foodCmd.Parameters.AddWithValue("id", request.FoodItemId);
                if (await foodCmd.ExecuteScalarAsync() == null)
                {
                    return Results.NotFound(new { message = "Nie znaleziono wybranego produktu." });
                }
            }

            Guid? existingId = null;
            decimal existingGrams = 0m;

            await using (var findCmd = new NpgsqlCommand(
                """
                SELECT "id", "amountGrams"
                FROM "fridgeItems"
                WHERE "userID" = @userId AND "foodItemID" = @foodId
                ORDER BY "updatedAt" DESC
                LIMIT 1;
                """,
                conn))
            {
                findCmd.Parameters.AddWithValue("userId", userId);
                findCmd.Parameters.AddWithValue("foodId", request.FoodItemId);
                await using var reader = await findCmd.ExecuteReaderAsync();
                if (await reader.ReadAsync())
                {
                    existingId = reader.GetGuid(0);
                    existingGrams = reader.GetDecimal(1);
                }
            }

            Guid targetId;
            if (existingId.HasValue)
            {
                targetId = existingId.Value;
                var newGrams = request.ReplaceAmount ? request.AmountGrams : existingGrams + request.AmountGrams;

                const string updateSql = """
                    UPDATE "fridgeItems"
                    SET "amountGrams" = @grams,
                        "expiresAt" = COALESCE(@expiresAt, "expiresAt"),
                        "updatedAt" = now()
                    WHERE "id" = @id AND "userID" = @userId;
                    """;

                await using var uCmd = new NpgsqlCommand(updateSql, conn);
                uCmd.Parameters.AddWithValue("id", targetId);
                uCmd.Parameters.AddWithValue("userId", userId);
                uCmd.Parameters.AddWithValue("grams", Math.Round(newGrams, 2));
                uCmd.Parameters.Add(DbHelpers.DateParam("expiresAt", request.ExpiresAt));
                await uCmd.ExecuteNonQueryAsync();
            }
            else
            {
                targetId = Guid.NewGuid();
                const string insertSql = """
                    INSERT INTO "fridgeItems" ("id", "userID", "foodItemID", "amountGrams", "expiresAt", "updatedAt")
                    VALUES (@id, @userId, @foodId, @grams, @expiresAt, now());
                    """;

                await using var iCmd = new NpgsqlCommand(insertSql, conn);
                iCmd.Parameters.AddWithValue("id", targetId);
                iCmd.Parameters.AddWithValue("userId", userId);
                iCmd.Parameters.AddWithValue("foodId", request.FoodItemId);
                iCmd.Parameters.AddWithValue("grams", Math.Round(request.AmountGrams, 2));
                iCmd.Parameters.Add(DbHelpers.DateParam("expiresAt", request.ExpiresAt));
                await iCmd.ExecuteNonQueryAsync();
            }

            var items = await GetFridgeItemsAsync(conn, userId);
            var updated = items.FirstOrDefault(i => i.Id == targetId);
            return Results.Ok(updated);
        });

        group.MapPut("/{id:guid}", async (
            Guid id,
            UpdateFridgeItemRequest request,
            ClaimsPrincipal principal,
            NpgsqlDataSource dataSource) =>
        {
            if (!principal.TryGetUserId(out var userId))
            {
                return Results.Unauthorized();
            }

            await using var conn = await dataSource.OpenConnectionAsync();

            if (request.AmountGrams <= 0)
            {
                await using var delCmd = new NpgsqlCommand(
                    """DELETE FROM "fridgeItems" WHERE "id" = @id AND "userID" = @userId;""",
                    conn);
                delCmd.Parameters.AddWithValue("id", id);
                delCmd.Parameters.AddWithValue("userId", userId);
                await delCmd.ExecuteNonQueryAsync();
                return Results.Ok(new { deleted = true });
            }

            const string sql = """
                UPDATE "fridgeItems"
                SET "amountGrams" = @grams,
                    "expiresAt" = @expiresAt,
                    "updatedAt" = now()
                WHERE "id" = @id AND "userID" = @userId;
                """;

            await using var cmd = new NpgsqlCommand(sql, conn);
            cmd.Parameters.AddWithValue("id", id);
            cmd.Parameters.AddWithValue("userId", userId);
            cmd.Parameters.AddWithValue("grams", Math.Round(request.AmountGrams, 2));
            cmd.Parameters.Add(DbHelpers.DateParam("expiresAt", request.ExpiresAt));
            var affected = await cmd.ExecuteNonQueryAsync();

            if (affected == 0)
            {
                return Results.NotFound(new { message = "Nie znaleziono pozycji w lodówce." });
            }

            var items = await GetFridgeItemsAsync(conn, userId);
            return Results.Ok(items.First(i => i.Id == id));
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
                """DELETE FROM "fridgeItems" WHERE "id" = @id AND "userID" = @userId;""",
                conn);
            cmd.Parameters.AddWithValue("id", id);
            cmd.Parameters.AddWithValue("userId", userId);
            var affected = await cmd.ExecuteNonQueryAsync();

            return affected > 0
                ? Results.Ok(new { message = "Usunięto produkt z lodówki." })
                : Results.NotFound(new { message = "Nie znaleziono pozycji w lodówce." });
        });
    }

    public static async Task<List<FridgeItemDto>> GetFridgeItemsAsync(NpgsqlConnection conn, Guid userId)
    {
        const string sql = """
            SELECT
                fi."id",
                fi."foodItemID",
                f."name",
                f."brand",
                fi."amountGrams",
                fi."expiresAt",
                f."caloriesPer100g",
                f."proteinPer100g",
                f."carbsPer100g",
                f."fatsPer100g",
                fi."updatedAt"
            FROM "fridgeItems" fi
            JOIN "foodItems" f ON f."id" = fi."foodItemID"
            WHERE fi."userID" = @userId
            ORDER BY fi."expiresAt" ASC NULLS LAST, f."name" ASC;
            """;

        await using var cmd = new NpgsqlCommand(sql, conn);
        cmd.Parameters.AddWithValue("userId", userId);

        var list = new List<FridgeItemDto>();
        await using var reader = await cmd.ExecuteReaderAsync();
        while (await reader.ReadAsync())
        {
            list.Add(new FridgeItemDto(
                Id: reader.GetGuid(0),
                FoodItemId: reader.GetGuid(1),
                FoodName: reader.GetString(2),
                Brand: reader.IsDBNull(3) ? null : reader.GetString(3),
                AmountGrams: reader.GetDecimal(4),
                ExpiresAt: reader.IsDBNull(5) ? null : reader.GetFieldValue<DateOnly>(5),
                CaloriesPer100g: reader.GetDecimal(6),
                ProteinPer100g: reader.GetDecimal(7),
                CarbsPer100g: reader.GetDecimal(8),
                FatsPer100g: reader.GetDecimal(9),
                UpdatedAt: reader.GetFieldValue<DateTimeOffset>(10)
            ));
        }

        return list;
    }
}
