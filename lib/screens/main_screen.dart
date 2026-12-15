import 'package:flutter/material.dart';
import 'package:your_macro/screens/add_meal_screen.dart';
import 'package:your_macro/screens/home_screen.dart';
import 'package:your_macro/screens/profile_screen.dart';
import 'package:your_macro/state/app_session.dart';
import 'package:your_macro/theme/app_theme.dart';
import 'package:your_macro/widgets/navigation_bar_bottom.dart';

class MainScreen extends StatefulWidget {
  const MainScreen({super.key});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  int _selectedIndex = 0;

  Future<void> _openAddMeal({
    DateTime? date,
    String mealType = 'lunch',
  }) async {
    final added = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => AddMealScreen(
          initialDate: date ?? DateTime.now(),
          initialMealType: mealType,
        ),
      ),
    );
    if (added == true && mounted) {
      SessionScope.read(context).notifyDataChanged();
    }
  }

  String _guessCurrentMealType() {
    final hour = DateTime.now().hour;
    if (hour < 11) return 'breakfast';
    if (hour < 16) return 'lunch';
    if (hour < 19) return 'snack';
    return 'dinner';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _selectedIndex,
        children: [
          HomeScreen(
            onOpenDiary: () => setState(() => _selectedIndex = 1),
            onOpenAddMeal: (mealType) => _openAddMeal(mealType: mealType),
          ),
          const _ComingSoonTab(
            icon: Icons.menu_book_outlined,
            title: 'Dziennik',
            subtitle: 'Szczegółowy widok posiłków pojawi się wkrótce.',
          ),
          const _ComingSoonTab(
            icon: Icons.bar_chart_rounded,
            title: 'Statystyki',
            subtitle: 'Wykresy postępów i wagi pojawią się wkrótce.',
          ),
          const ProfileScreen(),
        ],
      ),
      bottomNavigationBar: NavigationBarBottom(
        currentIndex: _selectedIndex,
        onTapTab: (index) => setState(() => _selectedIndex = index),
        onTapAdd: () => _openAddMeal(mealType: _guessCurrentMealType()),
      ),
    );
  }
}

class _ComingSoonTab extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;

  const _ComingSoonTab({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return SafeArea(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: p.accentTint,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 32, color: AppColors.primeAccent),
              ),
              const SizedBox(height: 14),
              Text(
                title,
                style: TextStyle(
                  color: p.textPrimary,
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                subtitle,
                textAlign: TextAlign.center,
                style: TextStyle(color: p.textSecondary, fontSize: 13),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
