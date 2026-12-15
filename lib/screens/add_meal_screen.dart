import 'package:flutter/material.dart';
import 'package:your_macro/api/api_client.dart';
import 'package:your_macro/models/macro_models.dart';
import 'package:your_macro/state/app_session.dart';
import 'package:your_macro/theme/app_theme.dart';
import 'package:your_macro/widgets/create_food_dialog.dart';
import 'package:your_macro/widgets/open_food_facts_sheet.dart';

enum _AddMealTab { recent, openFoodFacts, recipes }

class _SelectedFoodEntry {
  final FoodItem food;
  final ServingUnit? unit;
  final double quantity;

  const _SelectedFoodEntry({
    required this.food,
    this.unit,
    required this.quantity,
  });

  double get totalGrams =>
      unit?.gramsEquivalent != null ? quantity * unit!.gramsEquivalent! : quantity;

  double get calories => food.caloriesPer100g * totalGrams / 100.0;
}

class _SelectedRecipeEntry {
  final Recipe recipe;
  final double servings;

  const _SelectedRecipeEntry({required this.recipe, required this.servings});

  double get totalGrams {
    final total = recipe.ingredients.fold<double>(0, (s, i) => s + i.amountGrams);
    final div = recipe.servingsCount <= 0 ? 1.0 : recipe.servingsCount;
    return total * (servings / div);
  }

  double get calories => recipe.caloriesPerServing * servings;
}

class AddMealScreen extends StatefulWidget {
  final DateTime initialDate;
  final String initialMealType;

  const AddMealScreen({
    super.key,
    required this.initialDate,
    this.initialMealType = 'dinner',
  });

  @override
  State<AddMealScreen> createState() => _AddMealScreenState();
}

class _AddMealScreenState extends State<AddMealScreen> {
  late String _mealType;
  _AddMealTab _tab = _AddMealTab.recent;
  final _searchCtrl = TextEditingController();

  List<FoodItem> _foods = const [];
  List<Recipe> _recipes = const [];
  List<OpenFoodFactsProduct> _offResults = const [];

  final Map<String, _SelectedFoodEntry> _selectedFoods = {};
  final Map<String, _SelectedRecipeEntry> _selectedRecipes = {};

  bool _loading = true;
  bool _searchingOff = false;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _mealType = widget.initialMealType;
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadCatalog());
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadCatalog() async {
    try {
      final session = SessionScope.read(context);
      final results = await Future.wait([
        session.macroApi.getFoods(),
        session.macroApi.getRecipes(),
      ]);
      if (!mounted) return;
      setState(() {
        _foods = results[0] as List<FoodItem>;
        _recipes = results[1] as List<Recipe>;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _searchOpenFoodFactsInline() async {
    final query = _searchCtrl.text.trim();
    if (query.length < 2) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Wpisz co najmniej 2 znaki lub kod kreskowy EAN.'),
        ),
      );
      return;
    }

    setState(() => _searchingOff = true);
    try {
      final items =
          await SessionScope.read(context).macroApi.searchOpenFoodFacts(query);
      if (!mounted) return;
      setState(() {
        _offResults = items;
        _searchingOff = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _searchingOff = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    }
  }

  Future<void> _importFromOffAndSelect(OpenFoodFactsProduct product) async {
    try {
      final food = await SessionScope.read(context)
          .macroApi
          .importOpenFoodFactsProduct(product);
      if (!mounted) return;
      setState(() {
        _foods = [food, ..._foods.where((f) => f.id != food.id)];
        _selectedFoods[food.id] = _SelectedFoodEntry(
          food: food,
          quantity: 100,
        );
        _tab = _AddMealTab.recent;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    }
  }

  void _toggleFood(FoodItem food) {
    setState(() {
      if (_selectedFoods.containsKey(food.id)) {
        _selectedFoods.remove(food.id);
      } else {
        _selectedFoods[food.id] = _SelectedFoodEntry(food: food, quantity: 100);
      }
    });
  }

  void _toggleRecipe(Recipe recipe) {
    setState(() {
      if (_selectedRecipes.containsKey(recipe.id)) {
        _selectedRecipes.remove(recipe.id);
      } else {
        _selectedRecipes[recipe.id] = _SelectedRecipeEntry(
          recipe: recipe,
          servings: 1,
        );
      }
    });
  }

  Future<void> _editFoodPortion(FoodItem food) async {
    final current = _selectedFoods[food.id];
    ServingUnit? unit = current?.unit;
    final qtyCtrl = TextEditingController(
      text: (current?.quantity ?? 100).toStringAsFixed(0),
    );

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          title: Text(food.name),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: qtyCtrl,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  labelText: unit == null ? 'Gramatura (g)' : 'Liczba jednostek',
                ),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<ServingUnit?>(
                initialValue: unit,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Jednostka'),
                items: [
                  const DropdownMenuItem<ServingUnit?>(
                    value: null,
                    child: Text('gramy (g)'),
                  ),
                  ...food.servingUnits.map(
                    (u) => DropdownMenuItem<ServingUnit?>(
                      value: u,
                      child: Text(
                        '${u.unitName} (${u.gramsEquivalent?.round() ?? 0} g)',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ],
                onChanged: (next) {
                  setModalState(() {
                    unit = next;
                    qtyCtrl.text = next == null ? '100' : '1';
                  });
                },
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Anuluj'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Zastosuj'),
            ),
          ],
        ),
      ),
    );

    if (ok != true || !mounted) return;
    final parsed = double.tryParse(qtyCtrl.text.trim().replaceAll(',', '.'));
    if (parsed == null || parsed <= 0) return;

    setState(() {
      _selectedFoods[food.id] = _SelectedFoodEntry(
        food: food,
        unit: unit,
        quantity: parsed,
      );
    });
  }

  Future<void> _submitAll() async {
    final totalSelected = _selectedFoods.length + _selectedRecipes.length;
    if (totalSelected == 0) return;

    setState(() => _submitting = true);
    try {
      final api = SessionScope.read(context).macroApi;
      for (final entry in _selectedFoods.values) {
        await api.addMealItem(
          mealDate: widget.initialDate,
          mealType: _mealType,
          foodItemId: entry.food.id,
          servingUnitId: entry.unit?.id,
          quantity: entry.quantity,
        );
      }
      for (final entry in _selectedRecipes.values) {
        await api.addMealItem(
          mealDate: widget.initialDate,
          mealType: _mealType,
          recipeId: entry.recipe.id,
          quantity: entry.servings,
        );
      }
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  int get _selectedCount => _selectedFoods.length + _selectedRecipes.length;

  double get _selectedTotalGrams =>
      _selectedFoods.values.fold<double>(0, (s, e) => s + e.totalGrams) +
      _selectedRecipes.values.fold<double>(0, (s, e) => s + e.totalGrams);

  double get _selectedTotalKcal =>
      _selectedFoods.values.fold<double>(0, (s, e) => s + e.calories) +
      _selectedRecipes.values.fold<double>(0, (s, e) => s + e.calories);

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final query = _searchCtrl.text.trim().toLowerCase();

    final filteredFoods = query.isEmpty
        ? _foods
        : _foods
            .where((f) =>
                f.name.toLowerCase().contains(query) ||
                (f.brand?.toLowerCase().contains(query) ?? false))
            .toList();

    final filteredRecipes = query.isEmpty
        ? _recipes
        : _recipes
            .where((r) => r.name.toLowerCase().contains(query))
            .toList();

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            // Header ("Dzisiaj · Kolacja" + "Dodaj posiłek" + X)
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 12, 12, 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              '${formatPolishShortDate(widget.initialDate)} · ',
                              style: TextStyle(
                                color: p.textSecondary,
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            DropdownButton<String>(
                              value: _mealType,
                              isDense: true,
                              underline: const SizedBox.shrink(),
                              style: const TextStyle(
                                color: AppColors.primeAccent,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                              items: EnumLabels.mealTypes.entries
                                  .map(
                                    (e) => DropdownMenuItem(
                                      value: e.key,
                                      child: Text(e.value),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (v) {
                                if (v != null) setState(() => _mealType = v);
                              },
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Dodaj posiłek',
                          style: TextStyle(
                            color: p.textPrimary,
                            fontSize: 28,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(false),
                    icon: Icon(Icons.close, color: p.textSecondary),
                  ),
                ],
              ),
            ),

            // Search bar + Crimson barcode/OFF button
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _searchCtrl,
                      onChanged: (_) => setState(() {}),
                      onSubmitted: (_) {
                        if (_tab == _AddMealTab.openFoodFacts) {
                          _searchOpenFoodFactsInline();
                        }
                      },
                      decoration: InputDecoration(
                        prefixIcon: Icon(
                          Icons.search,
                          color: p.textSecondary,
                          size: 20,
                        ),
                        hintText: _tab == _AddMealTab.openFoodFacts
                            ? 'Wpisz nazwę lub kod EAN i naciśnij Enter...'
                            : 'Szukaj jedzenia...',
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () async {
                      final imported = await showOpenFoodFactsSheet(
                        context,
                        initialQuery: _searchCtrl.text.trim(),
                      );
                      if (imported != null && mounted) {
                        setState(() {
                          _foods = [
                            imported,
                            ..._foods.where((f) => f.id != imported.id),
                          ];
                          _selectedFoods[imported.id] = _SelectedFoodEntry(
                            food: imported,
                            quantity: 100,
                          );
                          _tab = _AddMealTab.recent;
                        });
                      }
                    },
                    child: Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: p.accentTint,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: AppColors.primeAccent.withValues(alpha: 0.4),
                        ),
                      ),
                      child: const Icon(
                        Icons.qr_code_scanner_rounded,
                        color: AppColors.primeAccent,
                        size: 22,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // 3 Pill Filter Tabs ("Ostatnie", "Open Food Facts", "Moje przepisy")
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: Row(
                children: [
                  _TabPill(
                    label: 'Ostatnie',
                    selected: _tab == _AddMealTab.recent,
                    onTap: () => setState(() => _tab = _AddMealTab.recent),
                  ),
                  const SizedBox(width: 8),
                  _TabPill(
                    label: 'Open Food Facts',
                    selected: _tab == _AddMealTab.openFoodFacts,
                    onTap: () {
                      setState(() => _tab = _AddMealTab.openFoodFacts);
                      if (_searchCtrl.text.trim().length >= 2 &&
                          _offResults.isEmpty) {
                        _searchOpenFoodFactsInline();
                      }
                    },
                  ),
                  const SizedBox(width: 8),
                  _TabPill(
                    label: 'Moje przepisy',
                    selected: _tab == _AddMealTab.recipes,
                    onTap: () => setState(() => _tab = _AddMealTab.recipes),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // List Body
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _tab == _AddMealTab.recent
                      ? _buildFoodsList(filteredFoods, p)
                      : _tab == _AddMealTab.openFoodFacts
                          ? _buildOffList(p)
                          : _buildRecipesList(filteredRecipes, p),
            ),

            // Sticky Bottom Summary Bar
            Container(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 16),
              decoration: BoxDecoration(
                color: p.card,
                border: Border(top: BorderSide(color: p.border)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            EnumLabels.mealLabel(_mealType),
                            style: TextStyle(
                              color: p.textPrimary,
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                            ),
                          ),
                          Text(
                            '$_selectedCount poz. · ${_selectedTotalGrams.round()} g',
                            style: TextStyle(
                              color: p.textSecondary,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                      RichText(
                        text: TextSpan(
                          children: [
                            TextSpan(
                              text: formatKcalNumber(_selectedTotalKcal),
                              style: TextStyle(
                                color: p.textPrimary,
                                fontSize: 20,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            TextSpan(
                              text: ' kcal',
                              style: TextStyle(
                                color: p.textSecondary,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: ElevatedButton(
                      onPressed:
                          (_selectedCount == 0 || _submitting) ? null : _submitAll,
                      child: _submitting
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : Text('Dodaj do dziennika ($_selectedCount)'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFoodsList(List<FoodItem> foods, AppPalette p) {
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 18),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Ostatnio dodawane',
              style: TextStyle(
                color: p.textPrimary,
                fontWeight: FontWeight.w700,
                fontSize: 14,
              ),
            ),
            Text(
              '${foods.length} produktów',
              style: const TextStyle(
                color: AppColors.primeAccent,
                fontWeight: FontWeight.w600,
                fontSize: 12,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        ...foods.map((food) {
          final selected = _selectedFoods[food.id];
          final isSelected = selected != null;
          final grams = selected?.totalGrams ?? 100.0;
          final factor = grams / 100.0;

          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: () => _editFoodPortion(food),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: p.card,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: isSelected ? AppColors.primeAccent : p.border,
                    width: isSelected ? 1.5 : 1,
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          RichText(
                            text: TextSpan(
                              children: [
                                TextSpan(
                                  text: food.name,
                                  style: TextStyle(
                                    color: p.textPrimary,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 14,
                                  ),
                                ),
                                TextSpan(
                                  text: '  ${grams.round()} g',
                                  style: TextStyle(
                                    color: p.textSecondary,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${(food.caloriesPer100g * factor).round()} kcal',
                            style: TextStyle(
                              color: p.textPrimary,
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'B ${(food.proteinPer100g * factor).toStringAsFixed(1)} g · '
                            'W ${(food.carbsPer100g * factor).toStringAsFixed(1)} g · '
                            'T ${(food.fatsPer100g * factor).toStringAsFixed(1)} g',
                            style: TextStyle(
                              color: p.textSecondary,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () => _toggleFood(food),
                      child: Container(
                        width: 30,
                        height: 30,
                        decoration: BoxDecoration(
                          color: isSelected ? AppColors.primeColor : p.cardMuted,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: isSelected ? AppColors.primeColor : p.border,
                          ),
                        ),
                        child: Icon(
                          isSelected ? Icons.check_rounded : Icons.add_rounded,
                          size: 18,
                          color: isSelected ? Colors.white : p.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }),
        const SizedBox(height: 4),
        TextButton.icon(
          onPressed: () async {
            final created = await showCreateFoodDialog(context);
            if (created != null && mounted) {
              setState(() {
                _foods = [created, ..._foods];
                _selectedFoods[created.id] = _SelectedFoodEntry(
                  food: created,
                  quantity: 100,
                );
              });
            }
          },
          icon: const Icon(
            Icons.add_circle_outline,
            size: 18,
            color: AppColors.primeAccent,
          ),
          label: const Text(
            'Nie ma produktu? Dodaj własny',
            style: TextStyle(
              color: AppColors.primeAccent,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        const SizedBox(height: 12),
      ],
    );
  }

  Widget _buildOffList(AppPalette p) {
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 18),
      children: [
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: _searchingOff ? null : _searchOpenFoodFactsInline,
            icon: _searchingOff
                ? const SizedBox(
                    width: 15,
                    height: 15,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.public, size: 18),
            label: Text(
              _searchCtrl.text.trim().isEmpty
                  ? 'Wpisz frazę w polu wyżej i szukaj w Open Food Facts'
                  : 'Szukaj „${_searchCtrl.text.trim()}” w Open Food Facts',
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (_offResults.isEmpty && !_searchingOff)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 32),
            child: Text(
              'Wpisz nazwę produktu (np. Skyr, Nutella) lub kod EAN i kliknij przycisk powyżej.',
              textAlign: TextAlign.center,
              style: TextStyle(color: p.textSecondary, fontSize: 13),
            ),
          )
        else
          ..._offResults.map((item) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.name,
                              style: TextStyle(
                                color: p.textPrimary,
                                fontWeight: FontWeight.w700,
                                fontSize: 14,
                              ),
                            ),
                            if (item.brand != null || item.barcode != null)
                              Text(
                                [
                                  if (item.brand != null) item.brand!,
                                  if (item.barcode != null)
                                    'EAN: ${item.barcode}',
                                ].join(' · '),
                                style: TextStyle(
                                  color: p.textSecondary,
                                  fontSize: 11,
                                ),
                              ),
                            const SizedBox(height: 4),
                            Text(
                              '${item.caloriesPer100g.round()} kcal · '
                              'B ${item.proteinPer100g.toStringAsFixed(1)}g · '
                              'W ${item.carbsPer100g.toStringAsFixed(1)}g · '
                              'T ${item.fatsPer100g.toStringAsFixed(1)}g',
                              style: TextStyle(
                                color: p.textSecondary,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                        ),
                        onPressed: () => _importFromOffAndSelect(item),
                        child: const Text('Dodaj'),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
      ],
    );
  }

  Widget _buildRecipesList(List<Recipe> recipes, AppPalette p) {
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 18),
      children: recipes.map((r) {
        final isSelected = _selectedRecipes.containsKey(r.id);
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: () => _toggleRecipe(r),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: p.card,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: isSelected ? AppColors.primeAccent : p.border,
                  width: isSelected ? 1.5 : 1,
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          r.name,
                          style: TextStyle(
                            color: p.textPrimary,
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '1 porcja · ${r.caloriesPerServing.round()} kcal · '
                          'B ${r.proteinPerServing.round()}g · W ${r.carbsPerServing.round()}g · T ${r.fatsPerServing.round()}g',
                          style: TextStyle(color: p.textSecondary, fontSize: 11),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      color: isSelected ? AppColors.primeColor : p.cardMuted,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      isSelected ? Icons.check_rounded : Icons.add_rounded,
                      size: 18,
                      color: isSelected ? Colors.white : p.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      }).toList(),
    );
  }
}

class _TabPill extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _TabPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 6),
          decoration: BoxDecoration(
            color: selected ? AppColors.primeColor : p.card,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: selected ? AppColors.primeColor : p.border,
            ),
          ),
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: selected ? Colors.white : p.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}
