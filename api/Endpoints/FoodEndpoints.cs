using System.Security.Claims;
using LocalApi.Data;
using LocalApi.Models;
using LocalApi.Services;
using Npgsql;

namespace LocalApi.Endpoints;

public static class FoodEndpoints
{
    public static void MapFoodEndpoints(this IEndpointRouteBuilder app)
    {
        var group = app.MapGroup("/api/foods").RequireAuthorization();

        group.MapGet("", async (
            string? search,
            ClaimsPrincipal principal,
            NpgsqlDataSource dataSource) =>
        {
            if (!principal.TryGetUserId(out var userId))
            {
                return Results.Unauthorized();
            }

            await using var conn = await dataSource.OpenConnectionAsync();

            var hasSearch = !string.IsNullOrWhiteSpace(search);
            var sql = hasSearch
                ? """
                  SELECT "id", "createdByUser", "name", "brand", "barcode",
                         "caloriesPer100g", "proteinPer100g", "carbsPer100g", "fatsPer100g",
                         "fiberPer100g", "sugarPer100g", "isVerified"
                  FROM "foodItems"
                  WHERE ("isVerified" = true OR "createdByUser" = @userId)
                    AND ("name" ILIKE @pattern OR COALESCE("brand", '') ILIKE @pattern OR COALESCE("barcode", '') ILIKE @pattern)
                  ORDER BY "isVerified" DESC, "name" ASC
                  LIMIT 100;
                  """
                : """
                  SELECT "id", "createdByUser", "name", "brand", "barcode",
                         "caloriesPer100g", "proteinPer100g", "carbsPer100g", "fatsPer100g",
                         "fiberPer100g", "sugarPer100g", "isVerified"
                  FROM "foodItems"
                  WHERE ("isVerified" = true OR "createdByUser" = @userId)
                  ORDER BY "isVerified" DESC, "name" ASC
                  LIMIT 100;
                  """;

            await using var cmd = new NpgsqlCommand(sql, conn);
            cmd.Parameters.AddWithValue("userId", userId);
            if (hasSearch)
            {
                cmd.Parameters.AddWithValue("pattern", $"%{search!.Trim()}%");
            }

            var foods = await ReadFoodsWithUnitsAsync(conn, cmd);
            return Results.Ok(foods);
        });

        group.MapPost("", async (
            CreateFoodItemRequest request,
            ClaimsPrincipal principal,
            NpgsqlDataSource dataSource) =>
        {
            if (!principal.TryGetUserId(out var userId))
            {
                return Results.Unauthorized();
            }

            if (string.IsNullOrWhiteSpace(request.Name))
            {
                return Results.BadRequest(new { message = "Nazwa produktu jest wymagana." });
            }

            if (request.CaloriesPer100g < 0 || request.ProteinPer100g < 0 || request.CarbsPer100g < 0 || request.FatsPer100g < 0)
            {
                return Results.BadRequest(new { message = "Wartości odżywcze nie mogą być ujemne." });
            }

            var foodId = Guid.NewGuid();
            await using var conn = await dataSource.OpenConnectionAsync();
            await using var tx = await conn.BeginTransactionAsync();

            const string insertFoodSql = """
                INSERT INTO "foodItems" (
                    "id", "createdByUser", "name", "brand", "barcode",
                    "caloriesPer100g", "proteinPer100g", "carbsPer100g", "fatsPer100g",
                    "fiberPer100g", "sugarPer100g", "isVerified"
                )
                VALUES (
                    @id, @userId, @name, @brand, @barcode,
                    @kcal, @p, @c, @f,
                    @fiber, @sugar, false
                );
                """;

            try
            {
                await using var cmd = new NpgsqlCommand(insertFoodSql, conn, tx);
                cmd.Parameters.AddWithValue("id", foodId);
                cmd.Parameters.AddWithValue("userId", userId);
                cmd.Parameters.AddWithValue("name", request.Name.Trim());
                cmd.Parameters.Add(DbHelpers.TextParam("brand", request.Brand));
                cmd.Parameters.Add(DbHelpers.TextParam("barcode", request.Barcode));
                cmd.Parameters.AddWithValue("kcal", Math.Clamp(request.CaloriesPer100g, 0m, 9999m));
                cmd.Parameters.AddWithValue("p", Math.Clamp(request.ProteinPer100g, 0m, 999m));
                cmd.Parameters.AddWithValue("c", Math.Clamp(request.CarbsPer100g, 0m, 999m));
                cmd.Parameters.AddWithValue("f", Math.Clamp(request.FatsPer100g, 0m, 999m));
                cmd.Parameters.Add(DbHelpers.DecimalParam("fiber", request.FiberPer100g));
                cmd.Parameters.Add(DbHelpers.DecimalParam("sugar", request.SugarPer100g));
                await cmd.ExecuteNonQueryAsync();
            }
            catch (PostgresException pgEx) when (pgEx.SqlState == PostgresErrorCodes.UniqueViolation)
            {
                await tx.RollbackAsync();
                return Results.Conflict(new { message = "Produkt o podanym kodzie kreskowym już istnieje w bazie." });
            }

            var createdUnits = new List<ServingUnitDto>();
            if (request.ServingUnits != null)
            {
                const string insertUnitSql = """
                    INSERT INTO "foodServingUnits" ("id", "foodItemID", "unitName", "gramsEquivalent")
                    VALUES (@id, @foodId, @name, @grams);
                    """;

                foreach (var unit in request.ServingUnits.Where(u => !string.IsNullOrWhiteSpace(u.UnitName) && u.GramsEquivalent > 0))
                {
                    var uId = Guid.NewGuid();
                    await using var uCmd = new NpgsqlCommand(insertUnitSql, conn, tx);
                    uCmd.Parameters.AddWithValue("id", uId);
                    uCmd.Parameters.AddWithValue("foodId", foodId);
                    uCmd.Parameters.AddWithValue("name", unit.UnitName.Trim());
                    uCmd.Parameters.AddWithValue("grams", unit.GramsEquivalent);
                    await uCmd.ExecuteNonQueryAsync();
                    createdUnits.Add(new ServingUnitDto(uId, unit.UnitName.Trim(), unit.GramsEquivalent));
                }
            }

            await tx.CommitAsync();

            return Results.Ok(new FoodItemDto(
                Id: foodId,
                CreatedByUser: userId,
                Name: request.Name.Trim(),
                Brand: string.IsNullOrWhiteSpace(request.Brand) ? null : request.Brand.Trim(),
                Barcode: string.IsNullOrWhiteSpace(request.Barcode) ? null : request.Barcode.Trim(),
                CaloriesPer100g: request.CaloriesPer100g,
                ProteinPer100g: request.ProteinPer100g,
                CarbsPer100g: request.CarbsPer100g,
                FatsPer100g: request.FatsPer100g,
                FiberPer100g: request.FiberPer100g,
                SugarPer100g: request.SugarPer100g,
                IsVerified: false,
                ServingUnits: createdUnits
            ));
        });

        // --- Open Food Facts integration ---
        group.MapGet("/openfoodfacts/search", async (
            string? query,
            OpenFoodFactsService offService,
            NpgsqlDataSource dataSource,
            CancellationToken ct) =>
        {
            if (string.IsNullOrWhiteSpace(query) || query.Trim().Length < 2)
            {
                return Results.BadRequest(new { message = "Wpisz co najmniej 2 znaki lub kod kreskowy EAN." });
            }

            var offItems = await offService.SearchAsync(query, pageSize: 20, ct);
            if (offItems.Count == 0)
            {
                return Results.Ok(Array.Empty<OpenFoodFactsProductDto>());
            }

            await using var conn = await dataSource.OpenConnectionAsync(ct);
            var enriched = await AttachExistingBarcodeIdsAsync(conn, offItems);
            return Results.Ok(enriched);
        });

        group.MapGet("/openfoodfacts/barcode/{barcode}", async (
            string barcode,
            OpenFoodFactsService offService,
            NpgsqlDataSource dataSource,
            CancellationToken ct) =>
        {
            if (string.IsNullOrWhiteSpace(barcode))
            {
                return Results.BadRequest(new { message = "Podaj kod kreskowy." });
            }

            var product = await offService.GetByBarcodeAsync(barcode, ct);
            if (product == null)
            {
                return Results.NotFound(new
                {
                    message = $"Nie znaleziono produktu o kodzie {barcode.Trim()} w bazie Open Food Facts."
                });
            }

            await using var conn = await dataSource.OpenConnectionAsync(ct);
            var enriched = await AttachExistingBarcodeIdsAsync(conn, [product]);
            return Results.Ok(enriched[0]);
        });

        group.MapPost("/openfoodfacts/import", async (
            ImportOpenFoodFactsRequest request,
            ClaimsPrincipal principal,
            NpgsqlDataSource dataSource) =>
        {
            if (!principal.TryGetUserId(out var userId))
            {
                return Results.Unauthorized();
            }

            if (string.IsNullOrWhiteSpace(request.Name))
            {
                return Results.BadRequest(new { message = "Nazwa importowanego produktu jest wymagana." });
            }

            var barcode = string.IsNullOrWhiteSpace(request.Barcode) ? null : request.Barcode.Trim();

            await using var conn = await dataSource.OpenConnectionAsync();

            if (barcode != null)
            {
                var existing = await GetSingleFoodByBarcodeAsync(conn, barcode);
                if (existing != null)
                {
                    return Results.Ok(existing);
                }
            }

            var foodId = Guid.NewGuid();
            await using var tx = await conn.BeginTransactionAsync();

            try
            {
                const string insertSql = """
                    INSERT INTO "foodItems" (
                        "id", "createdByUser", "name", "brand", "barcode",
                        "caloriesPer100g", "proteinPer100g", "carbsPer100g", "fatsPer100g",
                        "fiberPer100g", "sugarPer100g", "isVerified"
                    )
                    VALUES (
                        @id, @userId, @name, @brand, @barcode,
                        @kcal, @p, @c, @f,
                        @fiber, @sugar, true
                    );
                    """;

                await using (var cmd = new NpgsqlCommand(insertSql, conn, tx))
                {
                    cmd.Parameters.AddWithValue("id", foodId);
                    cmd.Parameters.AddWithValue("userId", userId);
                    cmd.Parameters.AddWithValue("name", request.Name.Trim());
                    cmd.Parameters.Add(DbHelpers.TextParam("brand", request.Brand));
                    cmd.Parameters.Add(DbHelpers.TextParam("barcode", barcode));
                    cmd.Parameters.AddWithValue("kcal", Math.Round(Math.Clamp(request.CaloriesPer100g, 0m, 9999m), 2));
                    cmd.Parameters.AddWithValue("p", Math.Round(Math.Clamp(request.ProteinPer100g, 0m, 999m), 2));
                    cmd.Parameters.AddWithValue("c", Math.Round(Math.Clamp(request.CarbsPer100g, 0m, 999m), 2));
                    cmd.Parameters.AddWithValue("f", Math.Round(Math.Clamp(request.FatsPer100g, 0m, 999m), 2));
                    cmd.Parameters.Add(DbHelpers.DecimalParam(
                        "fiber",
                        request.FiberPer100g.HasValue
                            ? Math.Round(Math.Clamp(request.FiberPer100g.Value, 0m, 999m), 2)
                            : null));
                    cmd.Parameters.Add(DbHelpers.DecimalParam(
                        "sugar",
                        request.SugarPer100g.HasValue
                            ? Math.Round(Math.Clamp(request.SugarPer100g.Value, 0m, 999m), 2)
                            : null));
                    await cmd.ExecuteNonQueryAsync();
                }

                var units = new List<ServingUnitDto>();
                if (request.ServingQuantityGrams is > 0m and <= 5000m)
                {
                    var unitId = Guid.NewGuid();
                    var unitName = string.IsNullOrWhiteSpace(request.ServingUnitName)
                        ? "porcja"
                        : request.ServingUnitName.Trim();
                    if (unitName.Length > 80)
                    {
                        unitName = unitName[..80];
                    }

                    await using var uCmd = new NpgsqlCommand(
                        """
                        INSERT INTO "foodServingUnits" ("id", "foodItemID", "unitName", "gramsEquivalent")
                        VALUES (@id, @foodId, @name, @grams);
                        """,
                        conn, tx);
                    uCmd.Parameters.AddWithValue("id", unitId);
                    uCmd.Parameters.AddWithValue("foodId", foodId);
                    uCmd.Parameters.AddWithValue("name", unitName);
                    uCmd.Parameters.AddWithValue("grams", Math.Round(request.ServingQuantityGrams.Value, 2));
                    await uCmd.ExecuteNonQueryAsync();

                    units.Add(new ServingUnitDto(unitId, unitName, Math.Round(request.ServingQuantityGrams.Value, 2)));
                }

                await tx.CommitAsync();

                return Results.Ok(new FoodItemDto(
                    Id: foodId,
                    CreatedByUser: userId,
                    Name: request.Name.Trim(),
                    Brand: string.IsNullOrWhiteSpace(request.Brand) ? null : request.Brand.Trim(),
                    Barcode: barcode,
                    CaloriesPer100g: Math.Round(Math.Clamp(request.CaloriesPer100g, 0m, 9999m), 2),
                    ProteinPer100g: Math.Round(Math.Clamp(request.ProteinPer100g, 0m, 999m), 2),
                    CarbsPer100g: Math.Round(Math.Clamp(request.CarbsPer100g, 0m, 999m), 2),
                    FatsPer100g: Math.Round(Math.Clamp(request.FatsPer100g, 0m, 999m), 2),
                    FiberPer100g: request.FiberPer100g,
                    SugarPer100g: request.SugarPer100g,
                    IsVerified: true,
                    ServingUnits: units
                ));
            }
            catch (PostgresException pgEx) when (pgEx.SqlState == PostgresErrorCodes.UniqueViolation && barcode != null)
            {
                await tx.RollbackAsync();
                var existing = await GetSingleFoodByBarcodeAsync(conn, barcode);
                return existing != null
                    ? Results.Ok(existing)
                    : Results.Conflict(new { message = "Produkt o tym kodzie kreskowym już istnieje." });
            }
        });
    }

    private static async Task<List<OpenFoodFactsProductDto>> AttachExistingBarcodeIdsAsync(
        NpgsqlConnection conn,
        List<OpenFoodFactsProductDto> items)
    {
        var barcodes = items
            .Where(i => !string.IsNullOrWhiteSpace(i.Barcode))
            .Select(i => i.Barcode!)
            .Distinct()
            .ToArray();

        if (barcodes.Length == 0)
        {
            return items;
        }

        var existingByBarcode = new Dictionary<string, Guid>(StringComparer.OrdinalIgnoreCase);
        await using (var cmd = new NpgsqlCommand(
            """SELECT "barcode", "id" FROM "foodItems" WHERE "barcode" = ANY(@barcodes);""",
            conn))
        {
            cmd.Parameters.AddWithValue("barcodes", barcodes);
            await using var reader = await cmd.ExecuteReaderAsync();
            while (await reader.ReadAsync())
            {
                if (!reader.IsDBNull(0))
                {
                    existingByBarcode[reader.GetString(0)] = reader.GetGuid(1);
                }
            }
        }

        return items
            .Select(i => i.Barcode != null && existingByBarcode.TryGetValue(i.Barcode, out var existingId)
                ? i with { ExistingFoodItemId = existingId }
                : i)
            .ToList();
    }

    private static async Task<FoodItemDto?> GetSingleFoodByBarcodeAsync(
        NpgsqlConnection conn,
        string barcode)
    {
        await using var cmd = new NpgsqlCommand(
            """
            SELECT "id", "createdByUser", "name", "brand", "barcode",
                   "caloriesPer100g", "proteinPer100g", "carbsPer100g", "fatsPer100g",
                   "fiberPer100g", "sugarPer100g", "isVerified"
            FROM "foodItems"
            WHERE "barcode" = @barcode
            LIMIT 1;
            """,
            conn);
        cmd.Parameters.AddWithValue("barcode", barcode);
        var list = await ReadFoodsWithUnitsAsync(conn, cmd);
        return list.FirstOrDefault();
    }

    private static async Task<List<FoodItemDto>> ReadFoodsWithUnitsAsync(
        NpgsqlConnection conn,
        NpgsqlCommand cmd)
    {
        var rawFoods = new List<(Guid Id, Guid? CreatedBy, string Name, string? Brand, string? Barcode, decimal Kcal, decimal P, decimal C, decimal F, decimal? Fiber, decimal? Sugar, bool Verified)>();

        await using (var reader = await cmd.ExecuteReaderAsync())
        {
            while (await reader.ReadAsync())
            {
                rawFoods.Add((
                    Id: reader.GetGuid(0),
                    CreatedBy: reader.IsDBNull(1) ? null : reader.GetGuid(1),
                    Name: reader.GetString(2),
                    Brand: reader.IsDBNull(3) ? null : reader.GetString(3),
                    Barcode: reader.IsDBNull(4) ? null : reader.GetString(4),
                    Kcal: reader.GetDecimal(5),
                    P: reader.GetDecimal(6),
                    C: reader.GetDecimal(7),
                    F: reader.GetDecimal(8),
                    Fiber: reader.IsDBNull(9) ? null : reader.GetDecimal(9),
                    Sugar: reader.IsDBNull(10) ? null : reader.GetDecimal(10),
                    Verified: reader.GetBoolean(11)
                ));
            }
        }

        var unitsByFood = new Dictionary<Guid, List<ServingUnitDto>>();
        if (rawFoods.Count > 0)
        {
            var ids = rawFoods.Select(f => f.Id).ToArray();
            const string unitsSql = """
                SELECT "id", "foodItemID", "unitName", "gramsEquivalent"
                FROM "foodServingUnits"
                WHERE "foodItemID" = ANY(@ids)
                ORDER BY "gramsEquivalent" ASC NULLS LAST;
                """;

            await using var uCmd = new NpgsqlCommand(unitsSql, conn);
            uCmd.Parameters.AddWithValue("ids", ids);
            await using var uReader = await uCmd.ExecuteReaderAsync();
            while (await uReader.ReadAsync())
            {
                var unitId = uReader.GetGuid(0);
                var foodId = uReader.GetGuid(1);
                var unitName = uReader.GetString(2);
                var grams = uReader.IsDBNull(3) ? (decimal?)null : uReader.GetDecimal(3);

                if (!unitsByFood.TryGetValue(foodId, out var list))
                {
                    list = [];
                    unitsByFood[foodId] = list;
                }
                list.Add(new ServingUnitDto(unitId, unitName, grams));
            }
        }

        return rawFoods.Select(f => new FoodItemDto(
            Id: f.Id,
            CreatedByUser: f.CreatedBy,
            Name: f.Name,
            Brand: f.Brand,
            Barcode: f.Barcode,
            CaloriesPer100g: f.Kcal,
            ProteinPer100g: f.P,
            CarbsPer100g: f.C,
            FatsPer100g: f.F,
            FiberPer100g: f.Fiber,
            SugarPer100g: f.Sugar,
            IsVerified: f.Verified,
            ServingUnits: unitsByFood.TryGetValue(f.Id, out var u) ? u : []
        )).ToList();
    }
}
