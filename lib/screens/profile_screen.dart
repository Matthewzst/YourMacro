import 'package:flutter/material.dart';
import 'package:your_macro/api/api_client.dart';
import 'package:your_macro/models/macro_models.dart';
import 'package:your_macro/state/app_session.dart';
import 'package:your_macro/theme/app_theme.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _firstNameCtrl = TextEditingController();
  final _lastNameCtrl = TextEditingController();
  final _heightCtrl = TextEditingController();
  final _weightCtrl = TextEditingController();

  final _kcalCtrl = TextEditingController();
  final _proteinCtrl = TextEditingController();
  final _carbsCtrl = TextEditingController();
  final _fatsCtrl = TextEditingController();
  final _targetWeightCtrl = TextEditingController();

  String? _gender;
  String? _birthDate;
  String _activityLevel = 'moderate';
  String _goalType = 'maintain';
  bool _recalculateOnProfileSave = false;

  List<WeightEntry> _weights = const [];
  bool _loading = true;
  bool _savingProfile = false;
  bool _savingGoals = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadProfile());
  }

  @override
  void dispose() {
    _firstNameCtrl.dispose();
    _lastNameCtrl.dispose();
    _heightCtrl.dispose();
    _weightCtrl.dispose();
    _kcalCtrl.dispose();
    _proteinCtrl.dispose();
    _carbsCtrl.dispose();
    _fatsCtrl.dispose();
    _targetWeightCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadProfile() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final session = SessionScope.read(context);
      final data = await session.macroApi.getProfile();
      if (!mounted) return;
      _applyProfileData(data);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Nie udało się załadować profilu: $e';
        _loading = false;
      });
    }
  }

  void _applyProfileData(ProfileData data) {
    final u = data.user;
    final g = data.activeGoal;

    _firstNameCtrl.text = u.firstName;
    _lastNameCtrl.text = u.lastName;
    _heightCtrl.text = u.heightCm?.toStringAsFixed(0) ?? '';
    _weightCtrl.text = u.currentWeightKg?.toStringAsFixed(1) ?? '';
    _gender = u.gender;
    _birthDate = u.birthDate;
    _activityLevel = EnumLabels.activityLevels.containsKey(u.activityLevel)
        ? u.activityLevel
        : 'moderate';

    if (g != null) {
      _kcalCtrl.text = g.targetCalories.toString();
      _proteinCtrl.text = g.targetProtein.toStringAsFixed(0);
      _carbsCtrl.text = g.targetCarbs.toStringAsFixed(0);
      _fatsCtrl.text = g.targetFats.toStringAsFixed(0);
      _targetWeightCtrl.text = g.targetWeight?.toStringAsFixed(1) ?? '';
      _goalType = EnumLabels.goalTypes.containsKey(g.goalType)
          ? g.goalType!
          : 'maintain';
    }

    setState(() {
      _weights = data.weightHistory;
      _loading = false;
    });
  }

  double? _parseDouble(TextEditingController c) =>
      double.tryParse(c.text.trim().replaceAll(',', '.'));

  Future<void> _saveProfile() async {
    if (_firstNameCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Imię nie może być puste.')),
      );
      return;
    }

    setState(() => _savingProfile = true);
    try {
      final session = SessionScope.read(context);
      final updated = await session.macroApi.updateProfile(
        firstName: _firstNameCtrl.text,
        lastName: _lastNameCtrl.text,
        gender: _gender,
        birthDate: _birthDate,
        heightCm: _parseDouble(_heightCtrl),
        activityLevel: _activityLevel,
        weightKg: _parseDouble(_weightCtrl),
        recalculateGoals: _recalculateOnProfileSave,
      );
      _applyProfileData(updated);
      session.updateProfileSnapshot(updated.user, updated.activeGoal);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Profil został zapisany.')),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    } finally {
      if (mounted) setState(() => _savingProfile = false);
    }
  }

  Future<void> _calculateGoalsAutomatically() async {
    setState(() => _savingGoals = true);
    try {
      final session = SessionScope.read(context);
      final calculated = await session.macroApi.calculateGoals(
        goalType: _goalType,
        targetWeight: _parseDouble(_targetWeightCtrl),
        save: true,
      );
      _kcalCtrl.text = calculated.targetCalories.toString();
      _proteinCtrl.text = calculated.targetProtein.toStringAsFixed(0);
      _carbsCtrl.text = calculated.targetCarbs.toStringAsFixed(0);
      _fatsCtrl.text = calculated.targetFats.toStringAsFixed(0);
      session.updateGoalSnapshot(calculated);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Obliczono i zapisano nowe cele BMR/TDEE!'),
        ),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    } finally {
      if (mounted) setState(() => _savingGoals = false);
    }
  }

  Future<void> _saveManualGoals() async {
    final kcal = int.tryParse(_kcalCtrl.text.trim());
    final p = _parseDouble(_proteinCtrl);
    final c = _parseDouble(_carbsCtrl);
    final f = _parseDouble(_fatsCtrl);

    if (kcal == null || p == null || c == null || f == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Wypełnij poprawnie pola kalorii i makro.')),
      );
      return;
    }

    setState(() => _savingGoals = true);
    try {
      final session = SessionScope.read(context);
      final saved = await session.macroApi.updateGoals(
        targetCalories: kcal,
        targetProtein: p,
        targetCarbs: c,
        targetFats: f,
        targetWeight: _parseDouble(_targetWeightCtrl),
        goalType: _goalType,
      );
      session.updateGoalSnapshot(saved);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Zapisano nowe cele makroskładników.')),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    } finally {
      if (mounted) setState(() => _savingGoals = false);
    }
  }

  Future<void> _addWeightDialog() async {
    final ctrl = TextEditingController(text: _weightCtrl.text);
    DateTime date = DateTime.now();

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          title: const Text('Dodaj pomiar wagi'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: ctrl,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'Waga (kg)'),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(child: Text('Data: ${formatDisplayDate(date)}')),
                  TextButton(
                    onPressed: () async {
                      final picked = await showDatePicker(
                        context: ctx,
                        initialDate: date,
                        firstDate: DateTime(2020),
                        lastDate: DateTime.now(),
                      );
                      if (picked != null) {
                        setModalState(() => date = picked);
                      }
                    },
                    child: const Text('Zmień'),
                  ),
                ],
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
              child: const Text('Dodaj'),
            ),
          ],
        ),
      ),
    );

    if (ok != true || !mounted) return;
    final kg = double.tryParse(ctrl.text.trim().replaceAll(',', '.'));
    if (kg == null) return;

    try {
      await SessionScope.read(context).macroApi.addWeight(
            weightKg: kg,
            loggedAt: formatIsoDate(date),
          );
      await _loadProfile();
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    }
  }

  Future<void> _confirmLogout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Wylogowanie'),
        content: const Text('Czy na pewno chcesz się wylogować z YourMacro?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Anuluj'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Wyloguj'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      await SessionScope.read(context).logout();
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = SessionScope.of(context);
    final p = AppPalette.of(context);
    final user = session.user;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Profil i cele'),
        actions: [
          TextButton.icon(
            onPressed: _confirmLogout,
            icon: const Icon(Icons.logout, size: 18, color: AppColors.primeAccent),
            label: const Text(
              'Wyloguj',
              style: TextStyle(color: AppColors.primeAccent),
            ),
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _loadProfile,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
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
                    '${user.email}\nAPI: ${session.baseUrl}',
                    style: TextStyle(
                      fontSize: 12,
                      color: p.textSecondary,
                    ),
                  ),
                  isThreeLine: true,
                ),
              ),
            const SizedBox(height: 10),
            Card(
              child: Column(
                children: [
                  SwitchListTile(
                    title: const Text(
                      'Ciemny motyw',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      session.isDarkMode
                          ? 'Aktywny: Dark Mode'
                          : 'Aktywny: Light Mode',
                      style: TextStyle(fontSize: 12, color: p.textSecondary),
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
                  Divider(height: 1, color: p.border),
                  ListTile(
                    leading: const Icon(
                      Icons.kitchen_outlined,
                      color: AppColors.primeAccent,
                    ),
                    title: const Text('Moja lodówka'),
                    subtitle: Text(
                      'Dostępna wkrótce',
                      style: TextStyle(fontSize: 12, color: p.textSecondary),
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Lodówka — dostępna wkrótce.'),
                        ),
                      );
                    },
                  ),
                  Divider(height: 1, color: p.border),
                  ListTile(
                    leading: const Icon(
                      Icons.restaurant_menu_outlined,
                      color: AppColors.primeAccent,
                    ),
                    title: const Text('Katalog przepisów'),
                    subtitle: Text(
                      'Dostępny wkrótce',
                      style: TextStyle(fontSize: 12, color: p.textSecondary),
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Katalog przepisów — dostępny wkrótce.'),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            if (_loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 48),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_error != null)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      Text(
                        _error!,
                        textAlign: TextAlign.center,
                        style: TextStyle(color: p.textSecondary),
                      ),
                      const SizedBox(height: 12),
                      ElevatedButton(
                        onPressed: _loadProfile,
                        child: const Text('Spróbuj ponownie'),
                      ),
                    ],
                  ),
                ),
              )
            else ...[
              // 1. Body & Profile Card
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Dane użytkownika i sylwetki',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _firstNameCtrl,
                              decoration: const InputDecoration(labelText: 'Imię'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextField(
                              controller: _lastNameCtrl,
                              decoration:
                                  const InputDecoration(labelText: 'Nazwisko'),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: DropdownButtonFormField<String?>(
                              initialValue: _gender,
                              decoration: const InputDecoration(labelText: 'Płeć'),
                              items: [
                                const DropdownMenuItem<String?>(
                                  value: null,
                                  child: Text('Nie podano'),
                                ),
                                ...EnumLabels.genders.entries.map(
                                  (e) => DropdownMenuItem<String?>(
                                    value: e.key,
                                    child: Text(e.value),
                                  ),
                                ),
                              ],
                              onChanged: (v) => setState(() => _gender = v),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 15),
                              ),
                              onPressed: () async {
                                final initial =
                                    DateTime.tryParse(_birthDate ?? '') ??
                                        DateTime(2001, 1, 1);
                                final picked = await showDatePicker(
                                  context: context,
                                  initialDate: initial,
                                  firstDate: DateTime(1930),
                                  lastDate: DateTime.now(),
                                );
                                if (picked != null) {
                                  setState(
                                    () => _birthDate = formatIsoDate(picked),
                                  );
                                }
                              },
                              icon: const Icon(Icons.cake_outlined, size: 18),
                              label: Text(_birthDate ?? 'Data ur.'),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _heightCtrl,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                decimal: true,
                              ),
                              decoration: const InputDecoration(
                                labelText: 'Wzrost (cm)',
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextField(
                              controller: _weightCtrl,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                decimal: true,
                              ),
                              decoration: const InputDecoration(
                                labelText: 'Aktualna waga (kg)',
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        initialValue: _activityLevel,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Poziom aktywności',
                        ),
                        items: EnumLabels.activityLevels.entries
                            .map(
                              (e) => DropdownMenuItem(
                                value: e.key,
                                child: Text(
                                  e.value,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            )
                            .toList(),
                        onChanged: (v) {
                          if (v != null) setState(() => _activityLevel = v);
                        },
                      ),
                      CheckboxListTile(
                        contentPadding: EdgeInsets.zero,
                        value: _recalculateOnProfileSave,
                        title: const Text(
                          'Automatycznie przelicz cele makro przy zapisie',
                          style: TextStyle(fontSize: 13),
                        ),
                        onChanged: (v) => setState(
                          () => _recalculateOnProfileSave = v ?? false,
                        ),
                      ),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: _savingProfile ? null : _saveProfile,
                          child: const Text('Zapisz dane profilu'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // 2. Macro Goals Card
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Cele kalorii i makroskładników',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            flex: 2,
                            child: DropdownButtonFormField<String>(
                              initialValue: _goalType,
                              decoration: const InputDecoration(
                                labelText: 'Typ celu',
                              ),
                              items: EnumLabels.goalTypes.entries
                                  .map(
                                    (e) => DropdownMenuItem(
                                      value: e.key,
                                      child: Text(e.value),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (v) {
                                if (v != null) setState(() => _goalType = v);
                              },
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextField(
                              controller: _targetWeightCtrl,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                decimal: true,
                              ),
                              decoration: const InputDecoration(
                                labelText: 'Cel wagi (kg)',
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: _savingGoals
                              ? null
                              : _calculateGoalsAutomatically,
                          icon: const Icon(Icons.calculate_outlined),
                          label: const Text(
                            'Oblicz automatycznie z sylwetki (BMR/TDEE)',
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _kcalCtrl,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'Kalorie (kcal)',
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextField(
                              controller: _proteinCtrl,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                decimal: true,
                              ),
                              decoration: const InputDecoration(
                                labelText: 'Białko (g)',
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _carbsCtrl,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                decimal: true,
                              ),
                              decoration: const InputDecoration(
                                labelText: 'Węglowodany (g)',
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextField(
                              controller: _fatsCtrl,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                decimal: true,
                              ),
                              decoration: const InputDecoration(
                                labelText: 'Tłuszcze (g)',
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: _savingGoals ? null : _saveManualGoals,
                          child: const Text('Zapisz cele makro'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // 3. Weight History Card
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'Historia pomiarów wagi',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          TextButton.icon(
                            onPressed: _addWeightDialog,
                            icon: const Icon(Icons.add, size: 18),
                            label: const Text('Dodaj pomiar'),
                          ),
                        ],
                      ),
                      if (_weights.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          child: Text(
                            'Brak zapisanych pomiarów wagi.',
                            style: TextStyle(color: p.textSecondary),
                          ),
                        )
                      else
                        ..._weights.take(10).map(
                          (w) => ListTile(
                            contentPadding: EdgeInsets.zero,
                            dense: true,
                            leading: const Icon(
                              Icons.monitor_weight_outlined,
                              color: AppColors.primeAccent,
                            ),
                            title: Text(
                              '${w.weightKg.toStringAsFixed(1)} kg',
                              style:
                                  const TextStyle(fontWeight: FontWeight.w600),
                            ),
                            subtitle: Text(w.loggedAt),
                            trailing: IconButton(
                              icon: const Icon(Icons.delete_outline, size: 18),
                              onPressed: () async {
                                await SessionScope.read(context)
                                    .macroApi
                                    .deleteWeight(w.id);
                                await _loadProfile();
                              },
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),
            ],
          ],
        ),
      ),
    );
  }
}
