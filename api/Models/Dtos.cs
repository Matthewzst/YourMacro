namespace LocalApi.Models;

public class UserAccount
{
    public Guid Id { get; set; }
    public string Email { get; set; } = string.Empty;
    public string PasswordHash { get; set; } = string.Empty;
    public string FirstName { get; set; } = string.Empty;
    public string LastName { get; set; } = string.Empty;
    public string? Gender { get; set; }
    public DateOnly? BirthDate { get; set; }
    public decimal? HeightCm { get; set; }
    public string ActivityLevel { get; set; } = "moderate";
    public DateTimeOffset CreatedAt { get; set; }
}

public record RegisterRequest(
    string Email,
    string Password,
    string? Name,
    string? FirstName,
    string? LastName,
    string? Gender,
    DateOnly? BirthDate,
    decimal? HeightCm,
    decimal? WeightKg,
    string? ActivityLevel,
    string? GoalType
);

public record LoginRequest(string Email, string Password);

public record UserDto(
    Guid Id,
    string Email,
    string FirstName,
    string LastName,
    string? Gender,
    DateOnly? BirthDate,
    decimal? HeightCm,
    string ActivityLevel,
    decimal? CurrentWeightKg
)
{
    public string FullName => $"{FirstName} {LastName}".Trim();
}

public record AuthResponse(
    string Token,
    UserDto User,
    UserGoalDto? ActiveGoal,
    string Message
);

public record UserGoalDto(
    Guid Id,
    int TargetCalories,
    decimal TargetProtein,
    decimal TargetCarbs,
    decimal TargetFats,
    decimal? TargetWeight,
    string? GoalType,
    DateOnly ValidFrom,
    DateOnly? ValidTo
);

public record WeightEntryDto(
    Guid Id,
    decimal WeightKg,
    DateOnly LoggedAt
);

public record ProfileResponse(
    UserDto User,
    UserGoalDto? ActiveGoal,
    List<WeightEntryDto> WeightHistory
);

public record UpdateProfileRequest(
    string FirstName,
    string LastName,
    string? Gender,
    DateOnly? BirthDate,
    decimal? HeightCm,
    string ActivityLevel,
    decimal? WeightKg,
    bool RecalculateGoals = false
);

public record UpdateGoalRequest(
    int TargetCalories,
    decimal TargetProtein,
    decimal TargetCarbs,
    decimal TargetFats,
    decimal? TargetWeight,
    string? GoalType
);

public record CalculateGoalRequest(
    string? GoalType,
    decimal? TargetWeight,
    bool Save = true
);

public record AddWeightRequest(
    decimal WeightKg,
    DateOnly? LoggedAt
);

public record ServingUnitDto(
    Guid Id,
    string UnitName,
    decimal? GramsEquivalent
);

public record FoodItemDto(
    Guid Id,
    Guid? CreatedByUser,
    string Name,
    string? Brand,
    string? Barcode,
    decimal CaloriesPer100g,
    decimal ProteinPer100g,
    decimal CarbsPer100g,
    decimal FatsPer100g,
    decimal? FiberPer100g,
    decimal? SugarPer100g,
    bool IsVerified,
    List<ServingUnitDto> ServingUnits
);

public record CreateServingUnitRequest(
    string UnitName,
    decimal GramsEquivalent
);

public record CreateFoodItemRequest(
    string Name,
    string? Brand,
    string? Barcode,
    decimal CaloriesPer100g,
    decimal ProteinPer100g,
    decimal CarbsPer100g,
    decimal FatsPer100g,
    decimal? FiberPer100g,
    decimal? SugarPer100g,
    List<CreateServingUnitRequest>? ServingUnits
);

public record OpenFoodFactsProductDto(
    string? Barcode,
    string Name,
    string? Brand,
    decimal CaloriesPer100g,
    decimal ProteinPer100g,
    decimal CarbsPer100g,
    decimal FatsPer100g,
    decimal? FiberPer100g,
    decimal? SugarPer100g,
    string? ServingSizeLabel,
    decimal? ServingQuantityGrams,
    Guid? ExistingFoodItemId
);

public record ImportOpenFoodFactsRequest(
    string? Barcode,
    string Name,
    string? Brand,
    decimal CaloriesPer100g,
    decimal ProteinPer100g,
    decimal CarbsPer100g,
    decimal FatsPer100g,
    decimal? FiberPer100g,
    decimal? SugarPer100g,
    string? ServingUnitName,
    decimal? ServingQuantityGrams
);

public record FridgeItemDto(
    Guid Id,
    Guid FoodItemId,
    string FoodName,
    string? Brand,
    decimal AmountGrams,
    DateOnly? ExpiresAt,
    decimal CaloriesPer100g,
    decimal ProteinPer100g,
    decimal CarbsPer100g,
    decimal FatsPer100g,
    DateTimeOffset UpdatedAt
);

public record UpsertFridgeItemRequest(
    Guid FoodItemId,
    decimal AmountGrams,
    DateOnly? ExpiresAt,
    bool ReplaceAmount = false
);

public record UpdateFridgeItemRequest(
    decimal AmountGrams,
    DateOnly? ExpiresAt
);

public record RecipeIngredientDto(
    Guid Id,
    Guid FoodItemId,
    string FoodName,
    decimal AmountGrams,
    decimal AvailableInFridgeGrams,
    decimal Calories,
    decimal Protein,
    decimal Carbs,
    decimal Fats
);

public record MissingIngredientDto(
    Guid FoodItemId,
    string FoodName,
    decimal RequiredGrams,
    decimal AvailableGrams,
    decimal MissingGrams
);

public record RecipeDto(
    Guid Id,
    Guid UserId,
    bool IsOwn,
    string Name,
    decimal ServingsCount,
    string? Instructions,
    decimal TotalCalories,
    decimal TotalProtein,
    decimal TotalCarbs,
    decimal TotalFats,
    decimal CaloriesPerServing,
    decimal ProteinPerServing,
    decimal CarbsPerServing,
    decimal FatsPerServing,
    int AvailableIngredientsCount,
    int TotalIngredientsCount,
    int FridgeMatchPercent,
    bool CanCookFromFridge,
    List<RecipeIngredientDto> Ingredients,
    List<MissingIngredientDto> MissingIngredients
);

public record CreateRecipeIngredientRequest(
    Guid FoodItemId,
    decimal AmountGrams
);

public record CreateRecipeRequest(
    string Name,
    decimal ServingsCount,
    string? Instructions,
    List<CreateRecipeIngredientRequest> Ingredients
);

public record CookRecipeRequest(
    string MealType,
    DateOnly? MealDate,
    decimal Servings = 1m,
    bool DeductFromFridge = true
);

public record MacroTotalsDto(
    decimal Calories,
    decimal Protein,
    decimal Carbs,
    decimal Fats
);

public record MealItemDto(
    Guid Id,
    Guid? FoodItemId,
    Guid? RecipeId,
    Guid? ServingUnitId,
    string Name,
    string? UnitName,
    decimal Quantity,
    decimal TotalGrams,
    decimal Calories,
    decimal Protein,
    decimal Carbs,
    decimal Fats
);

public record MealGroupDto(
    Guid? MealId,
    string MealType,
    MacroTotalsDto Totals,
    List<MealItemDto> Items
);

public record DailyMealsResponse(
    DateOnly Date,
    UserGoalDto Goal,
    MacroTotalsDto Totals,
    List<MealGroupDto> Meals
);

public record AddMealItemRequest(
    DateOnly? MealDate,
    string MealType,
    Guid? FoodItemId,
    Guid? RecipeId,
    Guid? ServingUnitId,
    decimal Quantity,
    decimal? GramsOverride
);

public record CalorieStatPointDto(
    string Label,
    DateOnly Date,
    decimal Calories,
    decimal Protein
);

public record StatsResponse(
    string Period,
    DateOnly StartDate,
    DateOnly EndDate,
    int TargetCalories,
    decimal TargetProtein,
    decimal? TargetWeight,
    int AverageCalories,
    decimal AverageProtein,
    int DaysInGoal,
    int TotalDays,
    decimal? CurrentWeightKg,
    decimal? StartWeightKg,
    decimal? WeightDeltaKg,
    List<CalorieStatPointDto> CaloriePoints,
    List<WeightEntryDto> WeightPoints
);
