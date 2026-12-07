using System.Security.Claims;
using LocalApi.Data;
using LocalApi.Models;
using LocalApi.Services;
using Microsoft.AspNetCore.Identity;
using Npgsql;

namespace LocalApi.Endpoints;

public static class AuthEndpoints
{
    public static void MapAuthEndpoints(this IEndpointRouteBuilder app)
    {
        var group = app.MapGroup("/api/auth");

        group.MapPost("/register", async (
            RegisterRequest request,
            NpgsqlDataSource dataSource,
            JwtTokenService jwtService) =>
        {
            var email = request.Email?.Trim().ToLowerInvariant() ?? string.Empty;
            var password = request.Password ?? string.Empty;

            var (firstName, lastName) = ExtractNames(request.FirstName, request.LastName, request.Name);

            if (string.IsNullOrWhiteSpace(email) || !email.Contains('@') || string.IsNullOrWhiteSpace(password) || string.IsNullOrWhiteSpace(firstName))
            {
                return Results.BadRequest(new { message = "Podaj poprawny adres e-mail, imię oraz hasło." });
            }

            if (password.Length < 6)
            {
                return Results.BadRequest(new { message = "Hasło musi mieć co najmniej 6 znaków." });
            }

            await using var conn = await dataSource.OpenConnectionAsync();

            await using (var checkCmd = new NpgsqlCommand("""SELECT 1 FROM "users" WHERE "email" = @email LIMIT 1;""", conn))
            {
                checkCmd.Parameters.AddWithValue("email", email);
                if (await checkCmd.ExecuteScalarAsync() != null)
                {
                    return Results.Conflict(new { message = "Użytkownik o podanym adresie e-mail już istnieje." });
                }
            }

            var userId = Guid.NewGuid();
            var gender = MacroCalculator.NormalizeGender(request.Gender);
            var activity = MacroCalculator.NormalizeActivityLevel(request.ActivityLevel);
            var heightCm = request.HeightCm is > 50m and < 280m ? request.HeightCm : null;

            var account = new UserAccount
            {
                Id = userId,
                Email = email,
                FirstName = firstName,
                LastName = lastName
            };
            var hasher = new PasswordHasher<UserAccount>();
            var passwordHash = hasher.HashPassword(account, password);

            await using var tx = await conn.BeginTransactionAsync();

            const string insertUserSql = """
                INSERT INTO "users" (
                    "id", "email", "passwordHash", "fristName", "lastName",
                    "gender", "birthDate", "heightcm", "activityLevel"
                )
                VALUES (
                    @id, @email, @hash, @firstName, @lastName,
                    CAST(@gender AS "gender_t"), @birthDate, @heightCm, CAST(@activity AS "activityLevel_t")
                );
                """;

            await using (var cmd = new NpgsqlCommand(insertUserSql, conn, tx))
            {
                cmd.Parameters.AddWithValue("id", userId);
                cmd.Parameters.AddWithValue("email", email);
                cmd.Parameters.AddWithValue("hash", passwordHash);
                cmd.Parameters.AddWithValue("firstName", firstName);
                cmd.Parameters.AddWithValue("lastName", lastName);
                cmd.Parameters.Add(DbHelpers.TextParam("gender", gender));
                cmd.Parameters.Add(DbHelpers.DateParam("birthDate", request.BirthDate));
                cmd.Parameters.Add(DbHelpers.DecimalParam("heightCm", heightCm));
                cmd.Parameters.AddWithValue("activity", activity);
                await cmd.ExecuteNonQueryAsync();
            }

            decimal? weightKg = request.WeightKg is > 20m and < 450m ? request.WeightKg : null;
            if (weightKg.HasValue)
            {
                await using var wCmd = new NpgsqlCommand(
                    """INSERT INTO "weightLoss" ("id", "userID", "weightKG", "loggedAt") VALUES (@id, @userId, @kg, @date);""",
                    conn, tx);
                wCmd.Parameters.AddWithValue("id", Guid.NewGuid());
                wCmd.Parameters.AddWithValue("userId", userId);
                wCmd.Parameters.AddWithValue("kg", weightKg.Value);
                wCmd.Parameters.AddWithValue("date", DateOnly.FromDateTime(DateTime.UtcNow));
                await wCmd.ExecuteNonQueryAsync();
            }

            var goalType = MacroCalculator.NormalizeGoalType(request.GoalType);
            var targets = MacroCalculator.CalculateTargets(gender, request.BirthDate, heightCm, weightKg, activity, goalType);
            var activeGoal = await DbHelpers.SaveNewActiveGoalAsync(
                conn,
                userId,
                targets.Calories,
                targets.Protein,
                targets.Carbs,
                targets.Fats,
                targetWeight: null,
                goalType: goalType,
                tx: tx
            );

            await tx.CommitAsync();

            var userDto = await DbHelpers.GetUserDtoAsync(conn, userId)
                          ?? new UserDto(userId, email, firstName, lastName, gender, request.BirthDate, heightCm, activity, weightKg);

            var token = jwtService.GenerateToken(userId, email, userDto.FullName);

            return Results.Ok(new AuthResponse(
                Token: token,
                User: userDto,
                ActiveGoal: activeGoal,
                Message: "Rejestracja zakończona sukcesem."
            ));
        });

        group.MapPost("/login", async (
            LoginRequest request,
            NpgsqlDataSource dataSource,
            JwtTokenService jwtService) =>
        {
            var email = request.Email?.Trim().ToLowerInvariant() ?? string.Empty;
            var password = request.Password ?? string.Empty;

            if (string.IsNullOrWhiteSpace(email) || string.IsNullOrWhiteSpace(password))
            {
                return Results.BadRequest(new { message = "Adres e-mail i hasło są wymagane." });
            }

            if (email == "katalog@yourmacro.pl")
            {
                return Results.Json(
                    new { message = "Nieprawidłowy adres e-mail lub hasło." },
                    statusCode: StatusCodes.Status401Unauthorized);
            }

            await using var conn = await dataSource.OpenConnectionAsync();

            const string sql = """
                SELECT "id", "email", "passwordHash", "fristName", "lastName"
                FROM "users"
                WHERE "email" = @email
                LIMIT 1;
                """;

            Guid userId;
            string passwordHash;
            string firstName;
            string lastName;

            await using (var cmd = new NpgsqlCommand(sql, conn))
            {
                cmd.Parameters.AddWithValue("email", email);
                await using var reader = await cmd.ExecuteReaderAsync();
                if (!await reader.ReadAsync())
                {
                    return Results.Json(
                        new { message = "Nieprawidłowy adres e-mail lub hasło." },
                        statusCode: StatusCodes.Status401Unauthorized);
                }

                userId = reader.GetGuid(0);
                passwordHash = reader.GetString(2);
                firstName = reader.GetString(3);
                lastName = reader.GetString(4);
            }

            var account = new UserAccount { Id = userId, Email = email, FirstName = firstName, LastName = lastName };
            var hasher = new PasswordHasher<UserAccount>();
            var verify = hasher.VerifyHashedPassword(account, passwordHash, password);
            if (verify == PasswordVerificationResult.Failed)
            {
                return Results.Json(
                    new { message = "Nieprawidłowy adres e-mail lub hasło." },
                    statusCode: StatusCodes.Status401Unauthorized);
            }

            var userDto = await DbHelpers.GetUserDtoAsync(conn, userId);
            if (userDto == null)
            {
                return Results.Json(
                    new { message = "Nie znaleziono konta użytkownika." },
                    statusCode: StatusCodes.Status401Unauthorized);
            }

            var activeGoal = await DbHelpers.GetActiveGoalAsync(conn, userId);
            var token = jwtService.GenerateToken(userId, email, userDto.FullName);

            return Results.Ok(new AuthResponse(
                Token: token,
                User: userDto,
                ActiveGoal: activeGoal,
                Message: "Logowanie zakończone sukcesem."
            ));
        });

        group.MapGet("/me", async (ClaimsPrincipal principal, NpgsqlDataSource dataSource) =>
        {
            if (!principal.TryGetUserId(out var userId))
            {
                return Results.Unauthorized();
            }

            await using var conn = await dataSource.OpenConnectionAsync();
            var user = await DbHelpers.GetUserDtoAsync(conn, userId);
            if (user == null)
            {
                return Results.Unauthorized();
            }

            var activeGoal = await DbHelpers.GetActiveGoalAsync(conn, userId);
            return Results.Ok(new { user, activeGoal });
        }).RequireAuthorization();
    }

    private static (string FirstName, string LastName) ExtractNames(string? firstName, string? lastName, string? fullName)
    {
        if (!string.IsNullOrWhiteSpace(firstName))
        {
            return (firstName.Trim(), (lastName ?? string.Empty).Trim());
        }

        if (!string.IsNullOrWhiteSpace(fullName))
        {
            var parts = fullName.Trim().Split(' ', 2, StringSplitOptions.RemoveEmptyEntries);
            return parts.Length switch
            {
                0 => (string.Empty, string.Empty),
                1 => (parts[0], string.Empty),
                _ => (parts[0], parts[1])
            };
        }

        return (string.Empty, string.Empty);
    }
}
