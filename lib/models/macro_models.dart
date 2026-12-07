double _toDouble(dynamic value, [double fallback = 0]) {
  if (value == null) return fallback;
  if (value is num) return value.toDouble();
  return double.tryParse(value.toString()) ?? fallback;
}

double? _toNullableDouble(dynamic value) {
  if (value == null) return null;
  if (value is num) return value.toDouble();
  return double.tryParse(value.toString());
}

int _toInt(dynamic value, [int fallback = 0]) {
  if (value == null) return fallback;
  if (value is int) return value;
  if (value is num) return value.round();
  return int.tryParse(value.toString()) ?? fallback;
}

String formatIsoDate(DateTime date) {
  final y = date.year.toString().padLeft(4, '0');
  final m = date.month.toString().padLeft(2, '0');
  final d = date.day.toString().padLeft(2, '0');
  return '$y-$m-$d';
}

String formatDisplayDate(DateTime date) {
  final d = date.day.toString().padLeft(2, '0');
  final m = date.month.toString().padLeft(2, '0');
  return '$d.$m.${date.year}';
}

const List<String> _plWeekdaysFull = [
  'Poniedziałek',
  'Wtorek',
  'Środa',
  'Czwartek',
  'Piątek',
  'Sobota',
  'Niedziela',
];

const List<String> _plWeekdaysShort = [
  'Pn',
  'Wt',
  'Śr',
  'Cz',
  'Pt',
  'Sb',
  'Nd',
];

const List<String> _plMonthsGenitive = [
  'stycznia',
  'lutego',
  'marca',
  'kwietnia',
  'maja',
  'czerwca',
  'lipca',
  'sierpnia',
  'września',
  'października',
  'listopada',
  'grudnia',
];

String formatPolishWeekdayAndDate(DateTime date) {
  final wd = _plWeekdaysFull[date.weekday - 1];
  final month = _plMonthsGenitive[date.month - 1];
  return '$wd, ${date.day} $month';
}

String formatPolishShortDate(DateTime date) {
  final month = _plMonthsGenitive[date.month - 1];
  return '${date.day} $month';
}

String polishWeekdayShort(DateTime date) => _plWeekdaysShort[date.weekday - 1];

String formatKcalNumber(num value) {
  final rounded = value.round();
  final neg = rounded < 0;
  final digits = rounded.abs().toString();
  final buf = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) {
      buf.write(' ');
    }
    buf.write(digits[i]);
  }
  return neg ? '-${buf.toString()}' : buf.toString();
}

class EnumLabels {
  static const Map<String, String> genders = {
    'male': 'Mężczyzna',
    'female': 'Kobieta',
  };

  static const Map<String, String> activityLevels = {
    'none': 'Brak / siedzący tryb',
    'light': 'Lekka (1-2 treningi/tydz.)',
    'moderate': 'Umiarkowana (3-4 treningi/tydz.)',
    'active': 'Wysoka (5-6 treningów/tydz.)',
    'veryActive': 'Bardzo wysoka (praca fizyczna + sport)',
  };

  static const Map<String, String> goalTypes = {
    'loseWeight': 'Redukcja masy',
    'maintain': 'Utrzymanie masy',
    'gainWeight': 'Budowa masy',
  };

  static const Map<String, String> mealTypes = {
    'breakfast': 'Śniadanie',
    'lunch': 'Obiad',
    'dinner': 'Kolacja',
    'snack': 'Przekąska',
  };

  static String mealLabel(String type) => mealTypes[type] ?? type;
  static String goalLabel(String? type) => goalTypes[type] ?? 'Utrzymanie masy';
  static String activityLabel(String? level) =>
      activityLevels[level] ?? 'Umiarkowana';
}

class UserProfile {
  final String id;
  final String email;
  final String firstName;
  final String lastName;
  final String? gender;
  final String? birthDate;
  final double? heightCm;
  final String activityLevel;
  final double? currentWeightKg;

  const UserProfile({
    required this.id,
    required this.email,
    required this.firstName,
    required this.lastName,
    this.gender,
    this.birthDate,
    this.heightCm,
    required this.activityLevel,
    this.currentWeightKg,
  });

  String get fullName {
    final combined = '$firstName $lastName'.trim();
    return combined.isEmpty ? email : combined;
  }

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    return UserProfile(
      id: json['id']?.toString() ?? '',
      email: json['email']?.toString() ?? '',
      firstName: json['firstName']?.toString() ?? '',
      lastName: json['lastName']?.toString() ?? '',
      gender: json['gender']?.toString(),
      birthDate: json['birthDate']?.toString(),
      heightCm: _toNullableDouble(json['heightCm']),
      activityLevel: json['activityLevel']?.toString() ?? 'moderate',
      currentWeightKg: _toNullableDouble(json['currentWeightKg']),
    );
  }
}

class UserGoal {
  final String id;
  final int targetCalories;
  final double targetProtein;
  final double targetCarbs;
  final double targetFats;
  final double? targetWeight;
  final String? goalType;
  final String validFrom;
  final String? validTo;

  const UserGoal({
    required this.id,
    required this.targetCalories,
    required this.targetProtein,
    required this.targetCarbs,
    required this.targetFats,
    this.targetWeight,
    this.goalType,
    required this.validFrom,
    this.validTo,
  });

  factory UserGoal.fromJson(Map<String, dynamic> json) {
    return UserGoal(
      id: json['id']?.toString() ?? '',
      targetCalories: _toInt(json['targetCalories'], 2200),
      targetProtein: _toDouble(json['targetProtein'], 140),
      targetCarbs: _toDouble(json['targetCarbs'], 250),
      targetFats: _toDouble(json['targetFats'], 70),
      targetWeight: _toNullableDouble(json['targetWeight']),
      goalType: json['goalType']?.toString(),
      validFrom: json['validFrom']?.toString() ?? '',
      validTo: json['validTo']?.toString(),
    );
  }
}

class WeightEntry {
  final String id;
  final double weightKg;
  final String loggedAt;

  const WeightEntry({
    required this.id,
    required this.weightKg,
    required this.loggedAt,
  });

  factory WeightEntry.fromJson(Map<String, dynamic> json) {
    return WeightEntry(
      id: json['id']?.toString() ?? '',
      weightKg: _toDouble(json['weightKg']),
      loggedAt: json['loggedAt']?.toString() ?? '',
    );
  }
}

class ProfileData {
  final UserProfile user;
  final UserGoal? activeGoal;
  final List<WeightEntry> weightHistory;

  const ProfileData({
    required this.user,
    required this.activeGoal,
    required this.weightHistory,
  });

  factory ProfileData.fromJson(Map<String, dynamic> json) {
    final weightsRaw = json['weightHistory'];
    return ProfileData(
      user: UserProfile.fromJson(
        Map<String, dynamic>.from(json['user'] as Map? ?? {}),
      ),
      activeGoal: json['activeGoal'] is Map
          ? UserGoal.fromJson(
              Map<String, dynamic>.from(json['activeGoal'] as Map),
            )
          : null,
      weightHistory: weightsRaw is List
          ? weightsRaw
              .whereType<Map>()
              .map((e) => WeightEntry.fromJson(Map<String, dynamic>.from(e)))
              .toList()
          : const [],
    );
  }
}

class ServingUnit {
  final String id;
  final String unitName;
  final double? gramsEquivalent;

  const ServingUnit({
    required this.id,
    required this.unitName,
    this.gramsEquivalent,
  });

  factory ServingUnit.fromJson(Map<String, dynamic> json) {
    return ServingUnit(
      id: json['id']?.toString() ?? '',
      unitName: json['unitName']?.toString() ?? '',
      gramsEquivalent: _toNullableDouble(json['gramsEquivalent']),
    );
  }
}

class FoodItem {
  final String id;
  final String name;
  final String? brand;
  final String? barcode;
  final double caloriesPer100g;
  final double proteinPer100g;
  final double carbsPer100g;
  final double fatsPer100g;
  final double? fiberPer100g;
  final double? sugarPer100g;
  final bool isVerified;
  final List<ServingUnit> servingUnits;

  const FoodItem({
    required this.id,
    required this.name,
    this.brand,
    this.barcode,
    required this.caloriesPer100g,
    required this.proteinPer100g,
    required this.carbsPer100g,
    required this.fatsPer100g,
    this.fiberPer100g,
    this.sugarPer100g,
    required this.isVerified,
    required this.servingUnits,
  });

  factory FoodItem.fromJson(Map<String, dynamic> json) {
    final unitsRaw = json['servingUnits'];
    return FoodItem(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      brand: json['brand']?.toString(),
      barcode: json['barcode']?.toString(),
      caloriesPer100g: _toDouble(json['caloriesPer100g']),
      proteinPer100g: _toDouble(json['proteinPer100g']),
      carbsPer100g: _toDouble(json['carbsPer100g']),
      fatsPer100g: _toDouble(json['fatsPer100g']),
      fiberPer100g: _toNullableDouble(json['fiberPer100g']),
      sugarPer100g: _toNullableDouble(json['sugarPer100g']),
      isVerified: json['isVerified'] == true,
      servingUnits: unitsRaw is List
          ? unitsRaw
              .whereType<Map>()
              .map((e) => ServingUnit.fromJson(Map<String, dynamic>.from(e)))
              .toList()
          : const [],
    );
  }
}

class OpenFoodFactsProduct {
  final String? barcode;
  final String name;
  final String? brand;
  final double caloriesPer100g;
  final double proteinPer100g;
  final double carbsPer100g;
  final double fatsPer100g;
  final double? fiberPer100g;
  final double? sugarPer100g;
  final String? servingSizeLabel;
  final double? servingQuantityGrams;
  final String? existingFoodItemId;

  const OpenFoodFactsProduct({
    this.barcode,
    required this.name,
    this.brand,
    required this.caloriesPer100g,
    required this.proteinPer100g,
    required this.carbsPer100g,
    required this.fatsPer100g,
    this.fiberPer100g,
    this.sugarPer100g,
    this.servingSizeLabel,
    this.servingQuantityGrams,
    this.existingFoodItemId,
  });

  bool get isAlreadyInDatabase =>
      existingFoodItemId != null && existingFoodItemId!.isNotEmpty;

  factory OpenFoodFactsProduct.fromJson(Map<String, dynamic> json) {
    return OpenFoodFactsProduct(
      barcode: json['barcode']?.toString(),
      name: json['name']?.toString() ?? '',
      brand: json['brand']?.toString(),
      caloriesPer100g: _toDouble(json['caloriesPer100g']),
      proteinPer100g: _toDouble(json['proteinPer100g']),
      carbsPer100g: _toDouble(json['carbsPer100g']),
      fatsPer100g: _toDouble(json['fatsPer100g']),
      fiberPer100g: _toNullableDouble(json['fiberPer100g']),
      sugarPer100g: _toNullableDouble(json['sugarPer100g']),
      servingSizeLabel: json['servingSizeLabel']?.toString(),
      servingQuantityGrams: _toNullableDouble(json['servingQuantityGrams']),
      existingFoodItemId: json['existingFoodItemId']?.toString(),
    );
  }
}

class FridgeItem {
  final String id;
  final String foodItemId;
  final String foodName;
  final String? brand;
  final double amountGrams;
  final String? expiresAt;
  final double caloriesPer100g;
  final double proteinPer100g;
  final double carbsPer100g;
  final double fatsPer100g;

  const FridgeItem({
    required this.id,
    required this.foodItemId,
    required this.foodName,
    this.brand,
    required this.amountGrams,
    this.expiresAt,
    required this.caloriesPer100g,
    required this.proteinPer100g,
    required this.carbsPer100g,
    required this.fatsPer100g,
  });

  double get totalCalories => caloriesPer100g * amountGrams / 100.0;
  double get totalProtein => proteinPer100g * amountGrams / 100.0;
  double get totalCarbs => carbsPer100g * amountGrams / 100.0;
  double get totalFats => fatsPer100g * amountGrams / 100.0;

  factory FridgeItem.fromJson(Map<String, dynamic> json) {
    return FridgeItem(
      id: json['id']?.toString() ?? '',
      foodItemId: json['foodItemId']?.toString() ?? '',
      foodName: json['foodName']?.toString() ?? '',
      brand: json['brand']?.toString(),
      amountGrams: _toDouble(json['amountGrams']),
      expiresAt: json['expiresAt']?.toString(),
      caloriesPer100g: _toDouble(json['caloriesPer100g']),
      proteinPer100g: _toDouble(json['proteinPer100g']),
      carbsPer100g: _toDouble(json['carbsPer100g']),
      fatsPer100g: _toDouble(json['fatsPer100g']),
    );
  }
}

class RecipeIngredient {
  final String id;
  final String foodItemId;
  final String foodName;
  final double amountGrams;
  final double availableInFridgeGrams;
  final double calories;
  final double protein;
  final double carbs;
  final double fats;

  const RecipeIngredient({
    required this.id,
    required this.foodItemId,
    required this.foodName,
    required this.amountGrams,
    required this.availableInFridgeGrams,
    required this.calories,
    required this.protein,
    required this.carbs,
    required this.fats,
  });

  factory RecipeIngredient.fromJson(Map<String, dynamic> json) {
    return RecipeIngredient(
      id: json['id']?.toString() ?? '',
      foodItemId: json['foodItemId']?.toString() ?? '',
      foodName: json['foodName']?.toString() ?? '',
      amountGrams: _toDouble(json['amountGrams']),
      availableInFridgeGrams: _toDouble(json['availableInFridgeGrams']),
      calories: _toDouble(json['calories']),
      protein: _toDouble(json['protein']),
      carbs: _toDouble(json['carbs']),
      fats: _toDouble(json['fats']),
    );
  }
}

class MissingIngredient {
  final String foodItemId;
  final String foodName;
  final double requiredGrams;
  final double availableGrams;
  final double missingGrams;

  const MissingIngredient({
    required this.foodItemId,
    required this.foodName,
    required this.requiredGrams,
    required this.availableGrams,
    required this.missingGrams,
  });

  factory MissingIngredient.fromJson(Map<String, dynamic> json) {
    return MissingIngredient(
      foodItemId: json['foodItemId']?.toString() ?? '',
      foodName: json['foodName']?.toString() ?? '',
      requiredGrams: _toDouble(json['requiredGrams']),
      availableGrams: _toDouble(json['availableGrams']),
      missingGrams: _toDouble(json['missingGrams']),
    );
  }
}

class Recipe {
  final String id;
  final String userId;
  final bool isOwn;
  final String name;
  final double servingsCount;
  final String? instructions;
  final double totalCalories;
  final double totalProtein;
  final double totalCarbs;
  final double totalFats;
  final double caloriesPerServing;
  final double proteinPerServing;
  final double carbsPerServing;
  final double fatsPerServing;
  final int availableIngredientsCount;
  final int totalIngredientsCount;
  final int fridgeMatchPercent;
  final bool canCookFromFridge;
  final List<RecipeIngredient> ingredients;
  final List<MissingIngredient> missingIngredients;

  const Recipe({
    required this.id,
    required this.userId,
    required this.isOwn,
    required this.name,
    required this.servingsCount,
    this.instructions,
    required this.totalCalories,
    required this.totalProtein,
    required this.totalCarbs,
    required this.totalFats,
    required this.caloriesPerServing,
    required this.proteinPerServing,
    required this.carbsPerServing,
    required this.fatsPerServing,
    required this.availableIngredientsCount,
    required this.totalIngredientsCount,
    required this.fridgeMatchPercent,
    required this.canCookFromFridge,
    required this.ingredients,
    required this.missingIngredients,
  });

  factory Recipe.fromJson(Map<String, dynamic> json) {
    final ingRaw = json['ingredients'];
    final missRaw = json['missingIngredients'];
    return Recipe(
      id: json['id']?.toString() ?? '',
      userId: json['userId']?.toString() ?? '',
      isOwn: json['isOwn'] == true,
      name: json['name']?.toString() ?? '',
      servingsCount: _toDouble(json['servingsCount'], 1),
      instructions: json['instructions']?.toString(),
      totalCalories: _toDouble(json['totalCalories']),
      totalProtein: _toDouble(json['totalProtein']),
      totalCarbs: _toDouble(json['totalCarbs']),
      totalFats: _toDouble(json['totalFats']),
      caloriesPerServing: _toDouble(json['caloriesPerServing']),
      proteinPerServing: _toDouble(json['proteinPerServing']),
      carbsPerServing: _toDouble(json['carbsPerServing']),
      fatsPerServing: _toDouble(json['fatsPerServing']),
      availableIngredientsCount: _toInt(json['availableIngredientsCount']),
      totalIngredientsCount: _toInt(json['totalIngredientsCount']),
      fridgeMatchPercent: _toInt(json['fridgeMatchPercent']),
      canCookFromFridge: json['canCookFromFridge'] == true,
      ingredients: ingRaw is List
          ? ingRaw
              .whereType<Map>()
              .map((e) => RecipeIngredient.fromJson(Map<String, dynamic>.from(e)))
              .toList()
          : const [],
      missingIngredients: missRaw is List
          ? missRaw
              .whereType<Map>()
              .map(
                (e) => MissingIngredient.fromJson(Map<String, dynamic>.from(e)),
              )
              .toList()
          : const [],
    );
  }
}

class MacroTotals {
  final double calories;
  final double protein;
  final double carbs;
  final double fats;

  const MacroTotals({
    required this.calories,
    required this.protein,
    required this.carbs,
    required this.fats,
  });

  factory MacroTotals.fromJson(Map<String, dynamic> json) {
    return MacroTotals(
      calories: _toDouble(json['calories']),
      protein: _toDouble(json['protein']),
      carbs: _toDouble(json['carbs']),
      fats: _toDouble(json['fats']),
    );
  }
}

class MealItemEntry {
  final String id;
  final String? foodItemId;
  final String? recipeId;
  final String? servingUnitId;
  final String name;
  final String? unitName;
  final double quantity;
  final double totalGrams;
  final double calories;
  final double protein;
  final double carbs;
  final double fats;

  const MealItemEntry({
    required this.id,
    this.foodItemId,
    this.recipeId,
    this.servingUnitId,
    required this.name,
    this.unitName,
    required this.quantity,
    required this.totalGrams,
    required this.calories,
    required this.protein,
    required this.carbs,
    required this.fats,
  });

  factory MealItemEntry.fromJson(Map<String, dynamic> json) {
    return MealItemEntry(
      id: json['id']?.toString() ?? '',
      foodItemId: json['foodItemId']?.toString(),
      recipeId: json['recipeId']?.toString(),
      servingUnitId: json['servingUnitId']?.toString(),
      name: json['name']?.toString() ?? '',
      unitName: json['unitName']?.toString(),
      quantity: _toDouble(json['quantity']),
      totalGrams: _toDouble(json['totalGrams']),
      calories: _toDouble(json['calories']),
      protein: _toDouble(json['protein']),
      carbs: _toDouble(json['carbs']),
      fats: _toDouble(json['fats']),
    );
  }
}

class MealGroup {
  final String? mealId;
  final String mealType;
  final MacroTotals totals;
  final List<MealItemEntry> items;

  const MealGroup({
    this.mealId,
    required this.mealType,
    required this.totals,
    required this.items,
  });

  factory MealGroup.fromJson(Map<String, dynamic> json) {
    final itemsRaw = json['items'];
    return MealGroup(
      mealId: json['mealId']?.toString(),
      mealType: json['mealType']?.toString() ?? 'breakfast',
      totals: MacroTotals.fromJson(
        Map<String, dynamic>.from(json['totals'] as Map? ?? {}),
      ),
      items: itemsRaw is List
          ? itemsRaw
              .whereType<Map>()
              .map((e) => MealItemEntry.fromJson(Map<String, dynamic>.from(e)))
              .toList()
          : const [],
    );
  }
}

class DailyMealsSummary {
  final String date;
  final UserGoal goal;
  final MacroTotals totals;
  final List<MealGroup> meals;

  const DailyMealsSummary({
    required this.date,
    required this.goal,
    required this.totals,
    required this.meals,
  });

  factory DailyMealsSummary.fromJson(Map<String, dynamic> json) {
    final mealsRaw = json['meals'];
    return DailyMealsSummary(
      date: json['date']?.toString() ?? '',
      goal: UserGoal.fromJson(
        Map<String, dynamic>.from(json['goal'] as Map? ?? {}),
      ),
      totals: MacroTotals.fromJson(
        Map<String, dynamic>.from(json['totals'] as Map? ?? {}),
      ),
      meals: mealsRaw is List
          ? mealsRaw
              .whereType<Map>()
              .map((e) => MealGroup.fromJson(Map<String, dynamic>.from(e)))
              .toList()
          : const [],
    );
  }
}

class CalorieStatPoint {
  final String label;
  final String date;
  final double calories;
  final double protein;

  const CalorieStatPoint({
    required this.label,
    required this.date,
    required this.calories,
    required this.protein,
  });

  factory CalorieStatPoint.fromJson(Map<String, dynamic> json) {
    return CalorieStatPoint(
      label: json['label']?.toString() ?? '',
      date: json['date']?.toString() ?? '',
      calories: _toDouble(json['calories']),
      protein: _toDouble(json['protein']),
    );
  }
}

class StatsSummary {
  final String period;
  final String startDate;
  final String endDate;
  final int targetCalories;
  final double targetProtein;
  final double? targetWeight;
  final int averageCalories;
  final double averageProtein;
  final int daysInGoal;
  final int totalDays;
  final double? currentWeightKg;
  final double? startWeightKg;
  final double? weightDeltaKg;
  final List<CalorieStatPoint> caloriePoints;
  final List<WeightEntry> weightPoints;

  const StatsSummary({
    required this.period,
    required this.startDate,
    required this.endDate,
    required this.targetCalories,
    required this.targetProtein,
    this.targetWeight,
    required this.averageCalories,
    required this.averageProtein,
    required this.daysInGoal,
    required this.totalDays,
    this.currentWeightKg,
    this.startWeightKg,
    this.weightDeltaKg,
    required this.caloriePoints,
    required this.weightPoints,
  });

  factory StatsSummary.fromJson(Map<String, dynamic> json) {
    final calRaw = json['caloriePoints'];
    final wRaw = json['weightPoints'];
    return StatsSummary(
      period: json['period']?.toString() ?? 'week',
      startDate: json['startDate']?.toString() ?? '',
      endDate: json['endDate']?.toString() ?? '',
      targetCalories: _toInt(json['targetCalories'], 2200),
      targetProtein: _toDouble(json['targetProtein'], 140),
      targetWeight: _toNullableDouble(json['targetWeight']),
      averageCalories: _toInt(json['averageCalories']),
      averageProtein: _toDouble(json['averageProtein']),
      daysInGoal: _toInt(json['daysInGoal']),
      totalDays: _toInt(json['totalDays'], 7),
      currentWeightKg: _toNullableDouble(json['currentWeightKg']),
      startWeightKg: _toNullableDouble(json['startWeightKg']),
      weightDeltaKg: _toNullableDouble(json['weightDeltaKg']),
      caloriePoints: calRaw is List
          ? calRaw
              .whereType<Map>()
              .map((e) => CalorieStatPoint.fromJson(Map<String, dynamic>.from(e)))
              .toList()
          : const [],
      weightPoints: wRaw is List
          ? wRaw
              .whereType<Map>()
              .map((e) => WeightEntry.fromJson(Map<String, dynamic>.from(e)))
              .toList()
          : const [],
    );
  }
}
