import 'package:flutter/material.dart';
import 'package:your_macro/screens/home_screen.dart';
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

  void _showComingSoon(String label) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('$label — dostępne wkrótce.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _selectedIndex,
        children: [
          HomeScreen(
            onOpenDiary: () => setState(() => _selectedIndex = 1),
            onOpenAddMeal: (_) => _showComingSoon('Dodawanie posiłków'),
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
          const _SimpleProfileTab(),
        ],
      ),
      bottomNavigationBar: NavigationBarBottom(
        currentIndex: _selectedIndex,
        onTapTab: (index) => setState(() => _selectedIndex = index),
        onTapAdd: () => _showComingSoon('Dodawanie posiłków'),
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

class _SimpleProfileTab extends StatelessWidget {
  const _SimpleProfileTab();

  @override
  Widget build(BuildContext context) {
    final session = SessionScope.of(context);
    final p = AppPalette.of(context);
    final user = session.user;

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          Text(
            'Profil',
            style: TextStyle(
              color: p.textPrimary,
              fontSize: 28,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 16),
          if (user != null)
            Card(
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: AppColors.primeColor,
                  child: Text(
                    user.firstName.isNotEmpty
                        ? user.firstName[0].toUpperCase()
                        : 'U',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                title: Text(
                  user.fullName,
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: p.textPrimary,
                  ),
                ),
                subtitle: Text(
                  user.email,
                  style: TextStyle(color: p.textSecondary, fontSize: 12),
                ),
              ),
            ),
          const SizedBox(height: 12),
          Card(
            child: SwitchListTile(
              title: const Text(
                'Ciemny motyw',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              secondary: Icon(
                session.isDarkMode
                    ? Icons.dark_mode_outlined
                    : Icons.light_mode_outlined,
                color: AppColors.primeAccent,
              ),
              value: session.isDarkMode,
              onChanged: (_) => session.toggleTheme(),
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () => session.logout(),
              icon: const Icon(Icons.logout, color: AppColors.primeAccent),
              label: const Text(
                'Wyloguj się',
                style: TextStyle(color: AppColors.primeAccent),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
