using LocalApi.Models;
using LocalApi.Services;
using Npgsql;
using NpgsqlTypes;

namespace LocalApi.Data;

public static class DbHelpers
{
    public static NpgsqlParameter TextParam(string name, string? value)
        => new(name, NpgsqlDbType.Text) { Value = string.IsNullOrWhiteSpace(value) ? DBNull.Value : value.Trim() };

    public static NpgsqlParameter DecimalParam(string name, decimal? value)
        => new(name, NpgsqlDbType.Numeric) { Value = value.HasValue ? value.Value : DBNull.Value };

    public static NpgsqlParameter DateParam(string name, DateOnly? value)
        => new(name, NpgsqlDbType.Date) { Value = value.HasValue ? value.Value : DBNull.Value };

    public static NpgsqlParameter UuidParam(string name, Guid? value)
        => new(name, NpgsqlDbType.Uuid) { Value = value.HasValue ? value.Value : DBNull.Value };

    public static async Task<UserDto?> GetUserDtoAsync(NpgsqlConnection conn, Guid userId, NpgsqlTransaction? tx = null)
    {
        const string sql = """
            SELECT
                u."id",
                u."email",
                u."fristName",
                u."lastName",
                u."gender"::text,
                u."birthDate",
                u."heightcm",
                u."activityLevel"::text,
                (
                    SELECT w."weightKG"
                    FROM "weightLoss" w
                    WHERE w."userID" = u."id"
                    ORDER BY w."loggedAt" DESC, w."id" DESC
                    LIMIT 1
                ) AS "currentWeight"
            FROM "users" u
            WHERE u."id" = @id;
            """;

        await using var cmd = new NpgsqlCommand(sql, conn, tx);
        cmd.Parameters.AddWithValue("id", userId);

        await using var reader = await cmd.ExecuteReaderAsync();
        if (!await reader.ReadAsync())
        {
            return null;
        }

        return new UserDto(
            Id: reader.GetGuid(0),
            Email: reader.GetString(1),
            FirstName: reader.GetString(2),
            LastName: reader.GetString(3),
            Gender: reader.IsDBNull(4) ? null : reader.GetString(4),
            BirthDate: reader.IsDBNull(5) ? null : reader.GetFieldValue<DateOnly>(5),
            HeightCm: reader.IsDBNull(6) ? null : reader.GetDecimal(6),
            ActivityLevel: reader.GetString(7),
            CurrentWeightKg: reader.IsDBNull(8) ? null : reader.GetDecimal(8)
        );
    }

    public static async Task<UserGoalDto?> GetActiveGoalAsync(
        NpgsqlConnection conn,
        Guid userId,
        DateOnly? forDate = null,
        NpgsqlTransaction? tx = null)
    {
        var date = forDate ?? DateOnly.FromDateTime(DateTime.UtcNow);
        const string sql = """
            SELECT
                "id",
                "targetCalories",
                "targetProtein",
                "targetCarbs",
                "targetFats",
                "targetWeight",
                "goalType"::text,
                "validFrom",
                "validTo"
            FROM "userGoals"
            WHERE "userID" = @userId
              AND "validFrom" <= @forDate
              AND ("validTo" IS NULL OR "validTo" >= @forDate)
            ORDER BY "validFrom" DESC, "id" DESC
            LIMIT 1;
            """;

        await using var cmd = new NpgsqlCommand(sql, conn, tx);
        cmd.Parameters.AddWithValue("userId", userId);
        cmd.Parameters.AddWithValue("forDate", date);

        await using var reader = await cmd.ExecuteReaderAsync();
        if (await reader.ReadAsync())
        {
            return ReadGoal(reader);
        }

        await reader.CloseAsync();

        const string fallbackSql = """
            SELECT
                "id",
                "targetCalories",
                "targetProtein",
                "targetCarbs",
                "targetFats",
                "targetWeight",
                "goalType"::text,
                "validFrom",
                "validTo"
            FROM "userGoals"
            WHERE "userID" = @userId
            ORDER BY "validFrom" DESC, "id" DESC
            LIMIT 1;
            """;

        await using var fallbackCmd = new NpgsqlCommand(fallbackSql, conn, tx);
        fallbackCmd.Parameters.AddWithValue("userId", userId);
        await using var fallbackReader = await fallbackCmd.ExecuteReaderAsync();
        if (await fallbackReader.ReadAsync())
        {
            return ReadGoal(fallbackReader);
        }

        return null;
    }

    private static UserGoalDto ReadGoal(NpgsqlDataReader reader) => new(
        Id: reader.GetGuid(0),
        TargetCalories: reader.GetInt32(1),
        TargetProtein: reader.GetDecimal(2),
        TargetCarbs: reader.GetDecimal(3),
        TargetFats: reader.GetDecimal(4),
        TargetWeight: reader.IsDBNull(5) ? null : reader.GetDecimal(5),
        GoalType: reader.IsDBNull(6) ? null : reader.GetString(6),
        ValidFrom: reader.GetFieldValue<DateOnly>(7),
        ValidTo: reader.IsDBNull(8) ? null : reader.GetFieldValue<DateOnly>(8)
    );

    public static async Task<UserGoalDto> SaveNewActiveGoalAsync(
        NpgsqlConnection conn,
        Guid userId,
        int targetCalories,
        decimal targetProtein,
        decimal targetCarbs,
        decimal targetFats,
        decimal? targetWeight,
        string? goalType,
        NpgsqlTransaction? tx = null)
    {
        var today = DateOnly.FromDateTime(DateTime.UtcNow);
        var normalizedGoalType = goalType != null && MacroCalculator.ValidGoalTypes.Contains(goalType)
            ? goalType
            : "maintain";

        const string closeOldSql = """
            UPDATE "userGoals"
            SET "validTo" = @yesterday
            WHERE "userID" = @userId
              AND "validTo" IS NULL
              AND "validFrom" < @today;

            DELETE FROM "userGoals"
            WHERE "userID" = @userId
              AND "validFrom" = @today
              AND "validTo" IS NULL;
            """;

        await using (var closeCmd = new NpgsqlCommand(closeOldSql, conn, tx))
        {
            closeCmd.Parameters.AddWithValue("userId", userId);
            closeCmd.Parameters.AddWithValue("today", today);
            closeCmd.Parameters.AddWithValue("yesterday", today.AddDays(-1));
            await closeCmd.ExecuteNonQueryAsync();
        }

        var goalId = Guid.NewGuid();
        const string insertSql = """
            INSERT INTO "userGoals" (
                "id", "userID", "targetCalories", "targetProtein", "targetCarbs",
                "targetFats", "targetWeight", "goalType", "validFrom", "validTo"
            )
            VALUES (
                @id, @userId, @calories, @protein, @carbs,
                @fats, @targetWeight, CAST(@goalType AS "goalType_t"), @validFrom, NULL
            );
            """;

        await using (var insertCmd = new NpgsqlCommand(insertSql, conn, tx))
        {
            insertCmd.Parameters.AddWithValue("id", goalId);
            insertCmd.Parameters.AddWithValue("userId", userId);
            insertCmd.Parameters.AddWithValue("calories", targetCalories);
            insertCmd.Parameters.AddWithValue("protein", targetProtein);
            insertCmd.Parameters.AddWithValue("carbs", targetCarbs);
            insertCmd.Parameters.AddWithValue("fats", targetFats);
            insertCmd.Parameters.Add(DecimalParam("targetWeight", targetWeight));
            insertCmd.Parameters.Add(TextParam("goalType", normalizedGoalType));
            insertCmd.Parameters.AddWithValue("validFrom", today);
            await insertCmd.ExecuteNonQueryAsync();
        }

        return new UserGoalDto(
            Id: goalId,
            TargetCalories: targetCalories,
            TargetProtein: targetProtein,
            TargetCarbs: targetCarbs,
            TargetFats: targetFats,
            TargetWeight: targetWeight,
            GoalType: normalizedGoalType,
            ValidFrom: today,
            ValidTo: null
        );
    }

    public static async Task<List<WeightEntryDto>> GetWeightHistoryAsync(
        NpgsqlConnection conn,
        Guid userId,
        int limit = 30,
        NpgsqlTransaction? tx = null)
    {
        const string sql = """
            SELECT "id", "weightKG", "loggedAt"
            FROM "weightLoss"
            WHERE "userID" = @userId
            ORDER BY "loggedAt" DESC, "id" DESC
            LIMIT @limit;
            """;

        await using var cmd = new NpgsqlCommand(sql, conn, tx);
        cmd.Parameters.AddWithValue("userId", userId);
        cmd.Parameters.AddWithValue("limit", limit);

        var items = new List<WeightEntryDto>();
        await using var reader = await cmd.ExecuteReaderAsync();
        while (await reader.ReadAsync())
        {
            items.Add(new WeightEntryDto(
                Id: reader.GetGuid(0),
                WeightKg: reader.GetDecimal(1),
                LoggedAt: reader.GetFieldValue<DateOnly>(2)
            ));
        }

        return items;
    }
}
