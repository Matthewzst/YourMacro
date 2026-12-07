using System.Security.Claims;
using LocalApi.Data;
using LocalApi.Models;
using LocalApi.Services;
using Npgsql;

namespace LocalApi.Endpoints;

public static class ProfileEndpoints
{
    public static void MapProfileEndpoints(this IEndpointRouteBuilder app)
    {
        var group = app.MapGroup("/api/profile").RequireAuthorization();

        group.MapGet("", async (ClaimsPrincipal principal, NpgsqlDataSource dataSource) =>
        {
            if (!principal.TryGetUserId(out var userId))
            {
                return Results.Unauthorized();
            }

            await using var conn = await dataSource.OpenConnectionAsync();
            var user = await DbHelpers.GetUserDtoAsync(conn, userId);
            if (user == null)
            {
                return Results.NotFound(new { message = "Nie znaleziono użytkownika." });
            }

            var goal = await DbHelpers.GetActiveGoalAsync(conn, userId);
            var weights = await DbHelpers.GetWeightHistoryAsync(conn, userId);

            return Results.Ok(new ProfileResponse(user, goal, weights));
        });

        group.MapPut("", async (
            UpdateProfileRequest request,
            ClaimsPrincipal principal,
            NpgsqlDataSource dataSource) =>
        {
            if (!principal.TryGetUserId(out var userId))
            {
                return Results.Unauthorized();
            }

            if (string.IsNullOrWhiteSpace(request.FirstName))
            {
                return Results.BadRequest(new { message = "Imię jest wymagane." });
            }

            var gender = MacroCalculator.NormalizeGender(request.Gender);
            var activity = MacroCalculator.NormalizeActivityLevel(request.ActivityLevel);
            var height = request.HeightCm is > 50m and < 280m ? request.HeightCm : null;

            await using var conn = await dataSource.OpenConnectionAsync();
            await using var tx = await conn.BeginTransactionAsync();

            const string updateSql = """
                UPDATE "users"
                SET "fristName" = @firstName,
                    "lastName" = @lastName,
                    "gender" = CAST(@gender AS "gender_t"),
                    "birthDate" = @birthDate,
                    "heightcm" = @height,
                    "activityLevel" = CAST(@activity AS "activityLevel_t")
                WHERE "id" = @userId;
                """;

            await using (var cmd = new NpgsqlCommand(updateSql, conn, tx))
            {
                cmd.Parameters.AddWithValue("userId", userId);
                cmd.Parameters.AddWithValue("firstName", request.FirstName.Trim());
                cmd.Parameters.AddWithValue("lastName", (request.LastName ?? string.Empty).Trim());
                cmd.Parameters.Add(DbHelpers.TextParam("gender", gender));
                cmd.Parameters.Add(DbHelpers.DateParam("birthDate", request.BirthDate));
                cmd.Parameters.Add(DbHelpers.DecimalParam("height", height));
                cmd.Parameters.AddWithValue("activity", activity);
                await cmd.ExecuteNonQueryAsync();
            }

            if (request.WeightKg is > 20m and < 450m)
            {
                var today = DateOnly.FromDateTime(DateTime.UtcNow);
                const string upsertWeightSql = """
                    DELETE FROM "weightLoss" WHERE "userID" = @userId AND "loggedAt" = @today;
                    INSERT INTO "weightLoss" ("id", "userID", "weightKG", "loggedAt")
                    VALUES (@id, @userId, @kg, @today);
                    """;
                await using var wCmd = new NpgsqlCommand(upsertWeightSql, conn, tx);
                wCmd.Parameters.AddWithValue("id", Guid.NewGuid());
                wCmd.Parameters.AddWithValue("userId", userId);
                wCmd.Parameters.AddWithValue("kg", request.WeightKg.Value);
                wCmd.Parameters.AddWithValue("today", today);
                await wCmd.ExecuteNonQueryAsync();
            }

            var currentUser = await DbHelpers.GetUserDtoAsync(conn, userId, tx);
            var currentGoal = await DbHelpers.GetActiveGoalAsync(conn, userId, tx: tx);

            if (request.RecalculateGoals && currentUser != null)
            {
                var goalType = currentGoal?.GoalType ?? "maintain";
                var targets = MacroCalculator.CalculateTargets(
                    currentUser.Gender,
                    currentUser.BirthDate,
                    currentUser.HeightCm,
                    currentUser.CurrentWeightKg,
                    currentUser.ActivityLevel,
                    goalType);

                currentGoal = await DbHelpers.SaveNewActiveGoalAsync(
                    conn,
                    userId,
                    targets.Calories,
                    targets.Protein,
                    targets.Carbs,
                    targets.Fats,
                    currentGoal?.TargetWeight,
                    goalType,
                    tx);
            }

            var weights = await DbHelpers.GetWeightHistoryAsync(conn, userId, tx: tx);
            await tx.CommitAsync();

            return Results.Ok(new ProfileResponse(currentUser!, currentGoal, weights));
        });

        group.MapPut("/goals", async (
            UpdateGoalRequest request,
            ClaimsPrincipal principal,
            NpgsqlDataSource dataSource) =>
        {
            if (!principal.TryGetUserId(out var userId))
            {
                return Results.Unauthorized();
            }

            if (request.TargetCalories < 800 || request.TargetCalories > 10000)
            {
                return Results.BadRequest(new { message = "Cel kalorii powinien mieścić się w przedziale 800 - 10000 kcal." });
            }

            await using var conn = await dataSource.OpenConnectionAsync();
            var saved = await DbHelpers.SaveNewActiveGoalAsync(
                conn,
                userId,
                request.TargetCalories,
                Math.Max(0m, request.TargetProtein),
                Math.Max(0m, request.TargetCarbs),
                Math.Max(0m, request.TargetFats),
                request.TargetWeight,
                request.GoalType
            );

            return Results.Ok(saved);
        });

        group.MapPost("/goals/calculate", async (
            CalculateGoalRequest request,
            ClaimsPrincipal principal,
            NpgsqlDataSource dataSource) =>
        {
            if (!principal.TryGetUserId(out var userId))
            {
                return Results.Unauthorized();
            }

            await using var conn = await dataSource.OpenConnectionAsync();
            var user = await DbHelpers.GetUserDtoAsync(conn, userId);
            if (user == null)
            {
                return Results.NotFound(new { message = "Nie znaleziono użytkownika." });
            }

            var existingGoal = await DbHelpers.GetActiveGoalAsync(conn, userId);
            var goalType = MacroCalculator.NormalizeGoalType(request.GoalType ?? existingGoal?.GoalType);
            var targetWeight = request.TargetWeight ?? existingGoal?.TargetWeight;

            var targets = MacroCalculator.CalculateTargets(
                user.Gender,
                user.BirthDate,
                user.HeightCm,
                user.CurrentWeightKg,
                user.ActivityLevel,
                goalType
            );

            if (!request.Save)
            {
                return Results.Ok(new UserGoalDto(
                    Id: existingGoal?.Id ?? Guid.Empty,
                    TargetCalories: targets.Calories,
                    TargetProtein: targets.Protein,
                    TargetCarbs: targets.Carbs,
                    TargetFats: targets.Fats,
                    TargetWeight: targetWeight,
                    GoalType: goalType,
                    ValidFrom: DateOnly.FromDateTime(DateTime.UtcNow),
                    ValidTo: null
                ));
            }

            var saved = await DbHelpers.SaveNewActiveGoalAsync(
                conn,
                userId,
                targets.Calories,
                targets.Protein,
                targets.Carbs,
                targets.Fats,
                targetWeight,
                goalType
            );

            return Results.Ok(saved);
        });

        group.MapPost("/weights", async (
            AddWeightRequest request,
            ClaimsPrincipal principal,
            NpgsqlDataSource dataSource) =>
        {
            if (!principal.TryGetUserId(out var userId))
            {
                return Results.Unauthorized();
            }

            if (request.WeightKg <= 20m || request.WeightKg >= 450m)
            {
                return Results.BadRequest(new { message = "Podaj prawidłową wagę (20 - 450 kg)." });
            }

            var date = request.LoggedAt ?? DateOnly.FromDateTime(DateTime.UtcNow);
            var entryId = Guid.NewGuid();

            await using var conn = await dataSource.OpenConnectionAsync();
            await using var cmd = new NpgsqlCommand(
                """
                DELETE FROM "weightLoss" WHERE "userID" = @userId AND "loggedAt" = @date;
                INSERT INTO "weightLoss" ("id", "userID", "weightKG", "loggedAt")
                VALUES (@id, @userId, @kg, @date);
                """,
                conn);
            cmd.Parameters.AddWithValue("id", entryId);
            cmd.Parameters.AddWithValue("userId", userId);
            cmd.Parameters.AddWithValue("kg", Math.Round(request.WeightKg, 2));
            cmd.Parameters.AddWithValue("date", date);
            await cmd.ExecuteNonQueryAsync();

            return Results.Ok(new WeightEntryDto(entryId, Math.Round(request.WeightKg, 2), date));
        });

        group.MapDelete("/weights/{id:guid}", async (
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
                """DELETE FROM "weightLoss" WHERE "id" = @id AND "userID" = @userId;""",
                conn);
            cmd.Parameters.AddWithValue("id", id);
            cmd.Parameters.AddWithValue("userId", userId);
            var affected = await cmd.ExecuteNonQueryAsync();

            return affected > 0
                ? Results.Ok(new { message = "Usunięto pomiar wagi." })
                : Results.NotFound(new { message = "Nie znaleziono pomiaru." });
        });
    }
}
