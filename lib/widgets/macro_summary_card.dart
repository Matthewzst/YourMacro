import 'package:flutter/material.dart';
import 'package:your_macro/models/macro_models.dart';
import 'package:your_macro/theme/app_theme.dart';

class MacroSummaryCard extends StatelessWidget {
  final MacroTotals totals;
  final UserGoal goal;

  const MacroSummaryCard({
    super.key,
    required this.totals,
    required this.goal,
  });

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final targetKcal = goal.targetCalories <= 0 ? 2000 : goal.targetCalories;
    final consumedKcal = totals.calories.round();
    final remaining = targetKcal - consumedKcal;
    final progress = (totals.calories / targetKcal).clamp(0.0, 1.0);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                SizedBox(
                  width: 84,
                  height: 84,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      SizedBox(
                        width: 84,
                        height: 84,
                        child: CircularProgressIndicator(
                          value: progress,
                          strokeWidth: 8,
                          backgroundColor: p.ringTrack,
                          valueColor: AlwaysStoppedAnimation<Color>(
                            remaining >= 0
                                ? AppColors.primeAccent
                                : AppColors.warning,
                          ),
                        ),
                      ),
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '${(progress * 100).round()}%',
                            style: TextStyle(
                              color: p.textPrimary,
                              fontWeight: FontWeight.bold,
                              fontSize: 17,
                            ),
                          ),
                          Text(
                            'celu',
                            style: TextStyle(
                              fontSize: 11,
                              color: p.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 18),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        EnumLabels.goalLabel(goal.goalType),
                        style: TextStyle(
                          color: p.textSecondary,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 4),
                      RichText(
                        text: TextSpan(
                          children: [
                            TextSpan(
                              text: '$consumedKcal',
                              style: TextStyle(
                                color: p.textPrimary,
                                fontSize: 28,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            TextSpan(
                              text: ' / $targetKcal kcal',
                              style: TextStyle(
                                color: p.textSecondary,
                                fontSize: 15,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: (remaining >= 0
                                  ? AppColors.success
                                  : AppColors.warning)
                              .withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          remaining >= 0
                              ? 'Pozostało: $remaining kcal'
                              : 'Przekroczono o ${remaining.abs()} kcal',
                          style: TextStyle(
                            color: remaining >= 0
                                ? AppColors.success
                                : AppColors.warning,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: _MacroBar(
                    label: 'Białko',
                    current: totals.protein,
                    target: goal.targetProtein,
                    color: AppColors.proteinColor,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _MacroBar(
                    label: 'Węgle',
                    current: totals.carbs,
                    target: goal.targetCarbs,
                    color: AppColors.carbsColor,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _MacroBar(
                    label: 'Tłuszcze',
                    current: totals.fats,
                    target: goal.targetFats,
                    color: AppColors.fatsColor,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _MacroBar extends StatelessWidget {
  final String label;
  final double current;
  final double target;
  final Color color;

  const _MacroBar({
    required this.label,
    required this.current,
    required this.target,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final safeTarget = target <= 0 ? 1.0 : target;
    final ratio = (current / safeTarget).clamp(0.0, 1.0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            color: AppColors.textSecondary,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(
            value: ratio,
            minHeight: 7,
            backgroundColor: AppColors.surfaceElevated,
            valueColor: AlwaysStoppedAnimation<Color>(color),
          ),
        ),
        const SizedBox(height: 5),
        Text(
          '${current.toStringAsFixed(0)} / ${target.toStringAsFixed(0)} g',
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

class MacroBadgesRow extends StatelessWidget {
  final double calories;
  final double protein;
  final double carbs;
  final double fats;

  const MacroBadgesRow({
    super.key,
    required this.calories,
    required this.protein,
    required this.carbs,
    required this.fats,
  });

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 4,
      children: [
        _badge('${calories.toStringAsFixed(0)} kcal', AppColors.caloriesColor),
        _badge('B: ${protein.toStringAsFixed(1)}g', AppColors.proteinColor),
        _badge('W: ${carbs.toStringAsFixed(1)}g', AppColors.carbsColor),
        _badge('T: ${fats.toStringAsFixed(1)}g', AppColors.fatsColor),
      ],
    );
  }

  Widget _badge(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
