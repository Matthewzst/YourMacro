namespace LocalApi.Services;

public static class MacroCalculator
{
    public static readonly HashSet<string> ValidGenders = ["male", "female"];
    public static readonly HashSet<string> ValidActivityLevels = ["none", "light", "moderate", "active", "veryActive"];
    public static readonly HashSet<string> ValidGoalTypes = ["loseWeight", "maintain", "gainWeight"];
    public static readonly HashSet<string> ValidMealTypes = ["breakfast", "lunch", "dinner", "snack"];

    public static string NormalizeActivityLevel(string? raw)
        => raw != null && ValidActivityLevels.Contains(raw) ? raw : "moderate";

    public static string? NormalizeGender(string? raw)
        => raw != null && ValidGenders.Contains(raw) ? raw : null;

    public static string NormalizeGoalType(string? raw)
        => raw != null && ValidGoalTypes.Contains(raw) ? raw : "maintain";

    public static (int Calories, decimal Protein, decimal Carbs, decimal Fats) CalculateTargets(
        string? gender,
        DateOnly? birthDate,
        decimal? heightCm,
        decimal? weightKg,
        string? activityLevel,
        string? goalType)
    {
        var w = weightKg is > 25m and < 400m ? weightKg.Value : 75m;
        var h = heightCm is > 100m and < 260m ? heightCm.Value : 178m;
        var today = DateOnly.FromDateTime(DateTime.UtcNow);
        var age = 25;
        if (birthDate.HasValue)
        {
            var computedAge = today.Year - birthDate.Value.Year;
            if (birthDate.Value > today.AddYears(-computedAge))
            {
                computedAge--;
            }
            if (computedAge is >= 12 and <= 110)
            {
                age = computedAge;
            }
        }

        var isFemale = string.Equals(gender, "female", StringComparison.OrdinalIgnoreCase);
        var bmr = (10m * w) + (6.25m * h) - (5m * age) + (isFemale ? -161m : 5m);

        var multiplier = NormalizeActivityLevel(activityLevel) switch
        {
            "none" => 1.2m,
            "light" => 1.375m,
            "moderate" => 1.55m,
            "active" => 1.725m,
            "veryActive" => 1.9m,
            _ => 1.55m
        };

        var tdee = bmr * multiplier;
        var normalizedGoal = NormalizeGoalType(goalType);
        var targetCaloriesDecimal = normalizedGoal switch
        {
            "loseWeight" => Math.Max(1200m, tdee - 400m),
            "gainWeight" => tdee + 300m,
            _ => tdee
        };

        var targetCalories = (int)Math.Round(targetCaloriesDecimal / 10m) * 10;

        var proteinFactor = normalizedGoal switch
        {
            "loseWeight" => 2.0m,
            "gainWeight" => 1.9m,
            _ => 1.8m
        };

        var protein = Math.Round(w * proteinFactor, 1);
        var fats = Math.Round(Math.Max(45m, w * 0.9m), 1);
        var remainingKcal = Math.Max(200m, targetCalories - (protein * 4m) - (fats * 9m));
        var carbs = Math.Round(remainingKcal / 4m, 1);

        return (targetCalories, protein, carbs, fats);
    }
}
