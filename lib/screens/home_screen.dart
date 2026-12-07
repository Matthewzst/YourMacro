import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:your_macro/api/api_client.dart';
import 'package:your_macro/models/macro_models.dart';
import 'package:your_macro/state/app_session.dart';
import 'package:your_macro/theme/app_theme.dart';

class HomeScreen extends StatefulWidget {
  final VoidCallback? onOpenDiary;
  final ValueChanged<String>? onOpenAddMeal;

  const HomeScreen({
    super.key,
    this.onOpenDiary,
    this.onOpenAddMeal,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  DailyMealsSummary? _summary;
  int _fridgeCount = 0;
  int _cookableRecipesCount = 0;
  bool _loading = true;
  String? _error;
  int _lastSeenRevision = -1;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final session = SessionScope.of(context);
    if (_lastSeenRevision != session.dataRevision) {
      _lastSeenRevision = session.dataRevision;
      _loadDashboard();
    }
  }

  Future<void> _loadDashboard() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final session = SessionScope.read(context);
      final today = DateTime.now();

      final dailyFuture = session.macroApi.getDailyMeals(today);
      final fridgeFuture =
          session.macroApi.getFridgeItems().catchError((_) => <FridgeItem>[]);
      final recipesFuture =
          session.macroApi.getRecipes().catchError((_) => <Recipe>[]);

      final results = await Future.wait([
        dailyFuture,
        fridgeFuture,
        recipesFuture,
      ]);

      if (!mounted) return;
      final fridgeList = results[1] as List<FridgeItem>;
      final recipesList = results[2] as List<Recipe>;

      setState(() {
        _summary = results[0] as DailyMealsSummary;
        _fridgeCount = fridgeList.length;
        _cookableRecipesCount =
            recipesList.where((r) => r.canCookFromFridge).length;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Nie udało się załadować podsumowania dnia: $e';
        _loading = false;
      });
    }
  }

  ({String mealType, MealItemEntry item})? _latestMealItem() {
    if (_summary == null) return null;
    for (final group in _summary!.meals.reversed) {
      if (group.items.isNotEmpty) {
        return (mealType: group.mealType, item: group.items.last);
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final session = SessionScope.of(context);
    final firstName = session.user?.firstName ?? '';
    final today = DateTime.now();
    final waterLiters = session.waterLitersFor(today);

    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _loadDashboard,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 24),
            children: [
              // Header matching mockup ("YourMacro · Poniedziałek, 7 grudnia" + "Cześć, Jan!")
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'YourMacro · ${formatPolishWeekdayAndDate(today)}',
                          style: TextStyle(
                            color: p.textSecondary,
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          firstName.isNotEmpty ? 'Cześć, $firstName!' : 'YourMacro',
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
                    tooltip: session.isDarkMode
                        ? 'Przełącz na jasny motyw'
                        : 'Przełącz na ciemny motyw',
                    onPressed: () => session.toggleTheme(),
                    style: IconButton.styleFrom(
                      backgroundColor: p.card,
                      side: BorderSide(color: p.border),
                    ),
                    icon: Icon(
                      session.isDarkMode
                          ? Icons.light_mode_outlined
                          : Icons.dark_mode_outlined,
                      size: 20,
                      color: p.textPrimary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              if (_loading && _summary == null)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 80),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (_error != null && _summary == null)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      children: [
                        const Icon(
                          Icons.cloud_off_outlined,
                          size: 38,
                          color: AppColors.warning,
                        ),
                        const SizedBox(height: 10),
                        Text(
                          _error!,
                          textAlign: TextAlign.center,
                          style: TextStyle(color: p.textSecondary),
                        ),
                        const SizedBox(height: 14),
                        ElevatedButton.icon(
                          onPressed: _loadDashboard,
                          icon: const Icon(Icons.refresh),
                          label: const Text('Spróbuj ponownie'),
                        ),
                      ],
                    ),
                  ),
                )
              else if (_summary != null) ...[
                _buildHeroCalorieCard(_summary!, p),
                const SizedBox(height: 12),
                _buildMacroCardsRow(_summary!, p),
                const SizedBox(height: 12),
                _buildWaterCard(today, waterLiters, session, p),
                const SizedBox(height: 18),
                _buildLastMealSection(p),
                const SizedBox(height: 16),
                _buildQuickModulesRow(p),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeroCalorieCard(DailyMealsSummary summary, AppPalette p) {
    final target =
        summary.goal.targetCalories <= 0 ? 2200 : summary.goal.targetCalories;
    final consumed = summary.totals.calories.round();
    final remaining = target - consumed;
    final progress = (summary.totals.calories / target).clamp(0.0, 1.0);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Twój bilans dzisiaj',
                  style: TextStyle(
                    color: p.textSecondary,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: p.cardMuted,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 6,
                        height: 6,
                        decoration: const BoxDecoration(
                          color: AppColors.primeAccent,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'Cel: ${formatKcalNumber(target)} kcal',
                        style: TextStyle(
                          color: p.textPrimary,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: 172,
              height: 172,
              child: CustomPaint(
                painter: _CalorieRingPainter(
                  progress: progress,
                  trackColor: p.ringTrack,
                  overBudget: remaining < 0,
                ),
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        formatKcalNumber(remaining.abs()),
                        style: TextStyle(
                          color: p.textPrimary,
                          fontSize: 38,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -1,
                          height: 1.05,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        remaining >= 0 ? 'kcal pozostało' : 'kcal ponad cel',
                        style: TextStyle(
                          color: p.textSecondary,
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                RichText(
                  text: TextSpan(
                    style: TextStyle(fontSize: 12, color: p.textSecondary),
                    children: [
                      const TextSpan(text: 'Zjedzone '),
                      TextSpan(
                        text: '${formatKcalNumber(consumed)} kcal',
                        style: TextStyle(
                          color: p.textPrimary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                RichText(
                  text: TextSpan(
                    style: TextStyle(fontSize: 12, color: p.textSecondary),
                    children: [
                      const TextSpan(text: 'Realizacja '),
                      TextSpan(
                        text: '${(progress * 100).round()}%',
                        style: TextStyle(
                          color: p.textPrimary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMacroCardsRow(DailyMealsSummary summary, AppPalette p) {
    return Row(
      children: [
        Expanded(
          child: _MacroMiniCard(
            label: 'Białko',
            current: summary.totals.protein,
            target: summary.goal.targetProtein,
            color: AppColors.primeAccent,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _MacroMiniCard(
            label: 'Węglowodany',
            current: summary.totals.carbs,
            target: summary.goal.targetCarbs,
            color: AppColors.carbsColor,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _MacroMiniCard(
            label: 'Tłuszcze',
            current: summary.totals.fats,
            target: summary.goal.targetFats,
            color: AppColors.fatsColor,
          ),
        ),
      ],
    );
  }

  Widget _buildWaterCard(
    DateTime today,
    double liters,
    AppSession session,
    AppPalette p,
  ) {
    const double targetLiters = 2.5;
    final filledSegments = ((liters / targetLiters) * 8).round().clamp(0, 8);

    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: p.cardMuted,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(
                Icons.water_drop_outlined,
                color: AppColors.primeAccent,
                size: 20,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  RichText(
                    text: TextSpan(
                      style: TextStyle(fontSize: 13, color: p.textPrimary),
                      children: [
                        const TextSpan(
                          text: 'Woda ',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                        TextSpan(
                          text:
                              '${liters.toStringAsFixed(2).replaceAll('.', ',')} / 2,5 l',
                          style: TextStyle(
                            color: p.textSecondary,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: List.generate(8, (i) {
                      final active = i < filledSegments;
                      return Expanded(
                        child: Container(
                          height: 5,
                          margin: EdgeInsets.only(right: i < 7 ? 4 : 0),
                          decoration: BoxDecoration(
                            color: active
                                ? AppColors.primeAccent
                                : p.ringTrack,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                      );
                    }),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            InkWell(
              onTap: () => session.addWater(today, 0.25),
              onLongPress: () => session.addWater(today, -liters),
              borderRadius: BorderRadius.circular(10),
              child: Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: p.cardMuted,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.add,
                  size: 18,
                  color: AppColors.primeAccent,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLastMealSection(AppPalette p) {
    final latest = _latestMealItem();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Ostatni posiłek',
              style: TextStyle(
                color: p.textPrimary,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
            TextButton(
              onPressed: widget.onOpenDiary,
              child: const Text(
                'Dziennik →',
                style: TextStyle(
                  color: AppColors.primeAccent,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
            ),
          ],
        ),
        Card(
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: latest != null
                ? widget.onOpenDiary
                : () => widget.onOpenAddMeal?.call('breakfast'),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: latest != null
                  ? Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                latest.item.name,
                                style: TextStyle(
                                  color: p.textPrimary,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 15,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                '${EnumLabels.mealLabel(latest.mealType)} · ${latest.item.totalGrams.toStringAsFixed(0)} g',
                                style: TextStyle(
                                  color: p.textSecondary,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Text(
                          '${latest.item.calories.round()} kcal',
                          style: TextStyle(
                            color: p.textPrimary,
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                          ),
                        ),
                      ],
                    )
                  : Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Jeszcze nic nie dodano dzisiaj. Dotknij, aby dodać pierwszy posiłek.',
                            style: TextStyle(
                              color: p.textSecondary,
                              fontSize: 13,
                            ),
                          ),
                        ),
                        const Icon(
                          Icons.add_circle,
                          color: AppColors.primeAccent,
                        ),
                      ],
                    ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          decoration: BoxDecoration(
            color: p.accentTint,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: AppColors.primeAccent.withValues(alpha: 0.25),
            ),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.local_fire_department_rounded,
                color: AppColors.primeAccent,
                size: 18,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: RichText(
                  text: TextSpan(
                    style: TextStyle(fontSize: 12, color: p.textSecondary),
                    children: [
                      TextSpan(
                        text: 'Dobre tempo! ',
                        style: TextStyle(
                          color: p.textPrimary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const TextSpan(
                        text: 'Konsekwentnie budujesz swój dzienny bilans.',
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildQuickModulesRow(AppPalette p) {
    return Row(
      children: [
        Expanded(
          child: Card(
            child: InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: () {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Lodówka — dostępna wkrótce.')),
                );
              },
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(9),
                      decoration: BoxDecoration(
                        color: p.accentTint,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.kitchen_outlined,
                        color: AppColors.primeAccent,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Lodówka',
                            style: TextStyle(
                              color: p.textPrimary,
                              fontWeight: FontWeight.w700,
                              fontSize: 14,
                            ),
                          ),
                          Text(
                            '$_fridgeCount produktów',
                            style: TextStyle(
                              color: p.textSecondary,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Card(
            child: InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: () {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Przepisy — dostępne wkrótce.')),
                );
              },
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(9),
                      decoration: BoxDecoration(
                        color: p.accentTint,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.restaurant_menu_outlined,
                        color: AppColors.primeAccent,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Przepisy',
                            style: TextStyle(
                              color: p.textPrimary,
                              fontWeight: FontWeight.w700,
                              fontSize: 14,
                            ),
                          ),
                          Text(
                            '$_cookableRecipesCount z lodówki',
                            style: TextStyle(
                              color: p.textSecondary,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _MacroMiniCard extends StatelessWidget {
  final String label;
  final double current;
  final double target;
  final Color color;

  const _MacroMiniCard({
    required this.label,
    required this.current,
    required this.target,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final safeTarget = target <= 0 ? 1.0 : target;
    final ratio = (current / safeTarget).clamp(0.0, 1.0);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: p.textSecondary,
                fontSize: 11,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 6),
            RichText(
              text: TextSpan(
                children: [
                  TextSpan(
                    text: current.round().toString(),
                    style: TextStyle(
                      color: p.textPrimary,
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  TextSpan(
                    text: '/${target.round()} g',
                    style: TextStyle(
                      color: p.textSecondary,
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: ratio,
                minHeight: 4,
                backgroundColor: p.ringTrack,
                valueColor: AlwaysStoppedAnimation<Color>(color),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CalorieRingPainter extends CustomPainter {
  final double progress;
  final Color trackColor;
  final bool overBudget;

  _CalorieRingPainter({
    required this.progress,
    required this.trackColor,
    required this.overBudget,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const strokeWidth = 11.0;
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) - strokeWidth) / 2;

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;

    canvas.drawCircle(center, radius, trackPaint);

    if (progress <= 0) return;

    final sweepAngle = 2 * math.pi * progress.clamp(0.02, 1.0);
    final rect = Rect.fromCircle(center: center, radius: radius);

    final activePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..shader = SweepGradient(
        startAngle: -math.pi / 2,
        endAngle: 3 * math.pi / 2,
        colors: overBudget
            ? const [AppColors.warning, AppColors.primeAccent]
            : const [AppColors.primeAccent, AppColors.primeColor, AppColors.primeAccent],
      ).createShader(rect);

    canvas.drawArc(rect, -math.pi / 2, sweepAngle, false, activePaint);
  }

  @override
  bool shouldRepaint(covariant _CalorieRingPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.trackColor != trackColor ||
        oldDelegate.overBudget != overBudget;
  }
}
