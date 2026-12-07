import 'package:your_macro/api/api_client.dart';
import 'package:your_macro/models/macro_models.dart';

class MacroApiService {
  final ApiClient _client;

  const MacroApiService(this._client);

  // --- Profile & Goals ---
  Future<ProfileData> getProfile() async {
    final data = await _client.get('/api/profile');
    return ProfileData.fromJson(Map<String, dynamic>.from(data as Map));
  }

  Future<ProfileData> updateProfile({
    required String firstName,
    required String lastName,
    String? gender,
    String? birthDate,
    double? heightCm,
    required String activityLevel,
    double? weightKg,
    bool recalculateGoals = false,
  }) async {
    final data = await _client.put(
      '/api/profile',
      body: {
        'firstName': firstName.trim(),
        'lastName': lastName.trim(),
        'gender': (gender == null || gender.isEmpty) ? null : gender,
        'birthDate': (birthDate == null || birthDate.isEmpty) ? null : birthDate,
        'heightCm': heightCm,
        'activityLevel': activityLevel,
        'weightKg': weightKg,
        'recalculateGoals': recalculateGoals,
      },
    );
    return ProfileData.fromJson(Map<String, dynamic>.from(data as Map));
  }

  Future<UserGoal> updateGoals({
    required int targetCalories,
    required double targetProtein,
    required double targetCarbs,
    required double targetFats,
    double? targetWeight,
    String? goalType,
  }) async {
    final data = await _client.put(
      '/api/profile/goals',
      body: {
        'targetCalories': targetCalories,
        'targetProtein': targetProtein,
        'targetCarbs': targetCarbs,
        'targetFats': targetFats,
        'targetWeight': targetWeight,
        'goalType': goalType,
      },
    );
    return UserGoal.fromJson(Map<String, dynamic>.from(data as Map));
  }

  Future<UserGoal> calculateGoals({
    String? goalType,
    double? targetWeight,
    bool save = true,
  }) async {
    final data = await _client.post(
      '/api/profile/goals/calculate',
      body: {
        'goalType': goalType,
        'targetWeight': targetWeight,
        'save': save,
      },
    );
    return UserGoal.fromJson(Map<String, dynamic>.from(data as Map));
  }

  Future<WeightEntry> addWeight({
    required double weightKg,
    String? loggedAt,
  }) async {
    final data = await _client.post(
      '/api/profile/weights',
      body: {
        'weightKg': weightKg,
        'loggedAt': (loggedAt == null || loggedAt.isEmpty) ? null : loggedAt,
      },
    );
    return WeightEntry.fromJson(Map<String, dynamic>.from(data as Map));
  }

  Future<void> deleteWeight(String id) async {
    await _client.delete('/api/profile/weights/$id');
  }

  // --- Foods ---
  Future<List<FoodItem>> getFoods({String? search}) async {
    final data = await _client.get('/api/foods', query: {'search': search});
    if (data is! List) return const [];
    return data
        .whereType<Map>()
        .map((e) => FoodItem.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  Future<FoodItem> createFood({
    required String name,
    String? brand,
    String? barcode,
    required double caloriesPer100g,
    required double proteinPer100g,
    required double carbsPer100g,
    required double fatsPer100g,
    double? fiberPer100g,
    double? sugarPer100g,
    String? defaultUnitName,
    double? defaultUnitGrams,
  }) async {
    final units = <Map<String, dynamic>>[];
    if (defaultUnitName != null &&
        defaultUnitName.trim().isNotEmpty &&
        defaultUnitGrams != null &&
        defaultUnitGrams > 0) {
      units.add({
        'unitName': defaultUnitName.trim(),
        'gramsEquivalent': defaultUnitGrams,
      });
    }

    final data = await _client.post(
      '/api/foods',
      body: {
        'name': name.trim(),
        'brand': (brand == null || brand.trim().isEmpty) ? null : brand.trim(),
        'barcode':
            (barcode == null || barcode.trim().isEmpty) ? null : barcode.trim(),
        'caloriesPer100g': caloriesPer100g,
        'proteinPer100g': proteinPer100g,
        'carbsPer100g': carbsPer100g,
        'fatsPer100g': fatsPer100g,
        'fiberPer100g': fiberPer100g,
        'sugarPer100g': sugarPer100g,
        'servingUnits': units,
      },
    );
    return FoodItem.fromJson(Map<String, dynamic>.from(data as Map));
  }

  // --- Open Food Facts ---
  Future<List<OpenFoodFactsProduct>> searchOpenFoodFacts(String query) async {
    final data = await _client.get(
      '/api/foods/openfoodfacts/search',
      query: {'query': query.trim()},
    );
    if (data is! List) return const [];
    return data
        .whereType<Map>()
        .map((e) => OpenFoodFactsProduct.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  Future<OpenFoodFactsProduct> getOpenFoodFactsByBarcode(String barcode) async {
    final cleaned = Uri.encodeComponent(barcode.trim());
    final data = await _client.get('/api/foods/openfoodfacts/barcode/$cleaned');
    return OpenFoodFactsProduct.fromJson(Map<String, dynamic>.from(data as Map));
  }

  Future<FoodItem> importOpenFoodFactsProduct(
    OpenFoodFactsProduct product,
  ) async {
    final data = await _client.post(
      '/api/foods/openfoodfacts/import',
      body: {
        'barcode': product.barcode,
        'name': product.name,
        'brand': product.brand,
        'caloriesPer100g': product.caloriesPer100g,
        'proteinPer100g': product.proteinPer100g,
        'carbsPer100g': product.carbsPer100g,
        'fatsPer100g': product.fatsPer100g,
        'fiberPer100g': product.fiberPer100g,
        'sugarPer100g': product.sugarPer100g,
        'servingUnitName': 'porcja',
        'servingQuantityGrams': product.servingQuantityGrams,
      },
    );
    return FoodItem.fromJson(Map<String, dynamic>.from(data as Map));
  }

  // --- Fridge ---
  Future<List<FridgeItem>> getFridgeItems() async {
    final data = await _client.get('/api/fridge');
    if (data is! List) return const [];
    return data
        .whereType<Map>()
        .map((e) => FridgeItem.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  Future<void> addFridgeItem({
    required String foodItemId,
    required double amountGrams,
    String? expiresAt,
    bool replaceAmount = false,
  }) async {
    await _client.post(
      '/api/fridge',
      body: {
        'foodItemId': foodItemId,
        'amountGrams': amountGrams,
        'expiresAt': (expiresAt == null || expiresAt.isEmpty) ? null : expiresAt,
        'replaceAmount': replaceAmount,
      },
    );
  }

  Future<void> updateFridgeItem({
    required String id,
    required double amountGrams,
    String? expiresAt,
  }) async {
    await _client.put(
      '/api/fridge/$id',
      body: {
        'amountGrams': amountGrams,
        'expiresAt': (expiresAt == null || expiresAt.isEmpty) ? null : expiresAt,
      },
    );
  }

  Future<void> deleteFridgeItem(String id) async {
    await _client.delete('/api/fridge/$id');
  }

  // --- Recipes ---
  Future<List<Recipe>> getRecipes() async {
    final data = await _client.get('/api/recipes');
    if (data is! List) return const [];
    return data
        .whereType<Map>()
        .map((e) => Recipe.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  Future<Recipe> createRecipe({
    required String name,
    required double servingsCount,
    String? instructions,
    required List<({String foodItemId, double amountGrams})> ingredients,
  }) async {
    final data = await _client.post(
      '/api/recipes',
      body: {
        'name': name.trim(),
        'servingsCount': servingsCount,
        'instructions': (instructions == null || instructions.trim().isEmpty)
            ? null
            : instructions.trim(),
        'ingredients': ingredients
            .map((i) => {
                  'foodItemId': i.foodItemId,
                  'amountGrams': i.amountGrams,
                })
            .toList(),
      },
    );
    return Recipe.fromJson(Map<String, dynamic>.from(data as Map));
  }

  Future<void> deleteRecipe(String id) async {
    await _client.delete('/api/recipes/$id');
  }

  Future<String> cookRecipe({
    required String recipeId,
    required String mealType,
    String? mealDate,
    double servings = 1,
    bool deductFromFridge = true,
  }) async {
    final data = await _client.post(
      '/api/recipes/$recipeId/cook',
      body: {
        'mealType': mealType,
        'mealDate': mealDate,
        'servings': servings,
        'deductFromFridge': deductFromFridge,
      },
    );
    if (data is Map && data['message'] != null) {
      return data['message'].toString();
    }
    return 'Dodano przepis do posiłków.';
  }

  // --- Daily Meals ---
  Future<DailyMealsSummary> getDailyMeals(DateTime date) async {
    final data = await _client.get(
      '/api/meals/daily',
      query: {'date': formatIsoDate(date)},
    );
    return DailyMealsSummary.fromJson(Map<String, dynamic>.from(data as Map));
  }

  Future<DailyMealsSummary> addMealItem({
    required DateTime mealDate,
    required String mealType,
    String? foodItemId,
    String? recipeId,
    String? servingUnitId,
    required double quantity,
  }) async {
    final data = await _client.post(
      '/api/meals/items',
      body: {
        'mealDate': formatIsoDate(mealDate),
        'mealType': mealType,
        'foodItemId': foodItemId,
        'recipeId': recipeId,
        'servingUnitId': servingUnitId,
        'quantity': quantity,
      },
    );
    return DailyMealsSummary.fromJson(Map<String, dynamic>.from(data as Map));
  }

  Future<DailyMealsSummary> deleteMealItem(String itemId) async {
    final data = await _client.delete('/api/meals/items/$itemId');
    return DailyMealsSummary.fromJson(Map<String, dynamic>.from(data as Map));
  }

  Future<StatsSummary> getStats(String period) async {
    final data = await _client.get(
      '/api/meals/stats',
      query: {'period': period},
    );
    return StatsSummary.fromJson(Map<String, dynamic>.from(data as Map));
  }
}
