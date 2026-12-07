using System.Text;
using LocalApi.Data;
using LocalApi.Endpoints;
using LocalApi.Services;
using Microsoft.AspNetCore.Authentication.JwtBearer;
using Microsoft.IdentityModel.Tokens;
using Npgsql;

var builder = WebApplication.CreateBuilder(args);

builder.Services.AddCors(options =>
{
    options.AddDefaultPolicy(policy =>
        policy.AllowAnyOrigin().AllowAnyHeader().AllowAnyMethod());
});

builder.Services.AddOpenApi();

var connectionString = builder.Configuration.GetConnectionString("DefaultConnection")
    ?? "Host=localhost;Port=5432;Database=yourmacro;Username=yourmacro;Password=yourmacro_pass";

builder.Services.AddSingleton(_ => NpgsqlDataSource.Create(connectionString));
builder.Services.AddSingleton<JwtTokenService>();
builder.Services.AddHttpClient<OpenFoodFactsService>(client =>
{
    client.Timeout = TimeSpan.FromSeconds(10);
    client.DefaultRequestHeaders.UserAgent.ParseAdd("YourMacro/1.0 (AcademicProject; contact@yourmacro.pl)");
    client.DefaultRequestHeaders.Accept.ParseAdd("application/json");
});

var jwtIssuer = builder.Configuration["Jwt:Issuer"] ?? "YourMacroApi";
var jwtAudience = builder.Configuration["Jwt:Audience"] ?? "YourMacroClient";
var jwtSecret = builder.Configuration["Jwt:SecretKey"]
    ?? "YourMacro_SuperSecret_Development_JwtKey_2026_Min32Chars!";

builder.Services
    .AddAuthentication(JwtBearerDefaults.AuthenticationScheme)
    .AddJwtBearer(options =>
    {
        options.MapInboundClaims = false;
        options.TokenValidationParameters = new TokenValidationParameters
        {
            ValidateIssuer = true,
            ValidateAudience = true,
            ValidateLifetime = true,
            ValidateIssuerSigningKey = true,
            ValidIssuer = jwtIssuer,
            ValidAudience = jwtAudience,
            IssuerSigningKey = new SymmetricSecurityKey(Encoding.UTF8.GetBytes(jwtSecret))
        };
    });

builder.Services.AddAuthorization();

var app = builder.Build();

app.UseCors();
app.UseAuthentication();
app.UseAuthorization();

if (app.Environment.IsDevelopment())
{
    app.MapOpenApi();
}

using (var scope = app.Services.CreateScope())
{
    var dataSource = scope.ServiceProvider.GetRequiredService<NpgsqlDataSource>();
    var logger = scope.ServiceProvider.GetRequiredService<ILoggerFactory>().CreateLogger("DatabaseInitializer");
    await DatabaseInitializer.InitializeAsync(dataSource, logger);
}

app.MapGet("/api/health", async (NpgsqlDataSource dataSource) =>
{
    await using var conn = await dataSource.OpenConnectionAsync();
    await using var cmd = new NpgsqlCommand("SELECT 1;", conn);
    await cmd.ExecuteScalarAsync();
    return Results.Ok(new { status = "healthy", database = "postgresql" });
});

app.MapAuthEndpoints();
app.MapProfileEndpoints();
app.MapFoodEndpoints();
app.MapFridgeEndpoints();
app.MapRecipeEndpoints();
app.MapMealEndpoints();

app.Run();
