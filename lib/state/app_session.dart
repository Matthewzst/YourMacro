import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:your_macro/api/api_client.dart';
import 'package:your_macro/api/auth_api_service.dart';
import 'package:your_macro/api/macro_api_service.dart';
import 'package:your_macro/config/api_config.dart';
import 'package:your_macro/models/macro_models.dart';
import 'package:your_macro/storage/local_store.dart';

class AppSession extends ChangeNotifier {
  static const _tokenKey = 'jwt_token';
  static const _baseUrlKey = 'api_base_url';
  static const _themeKey = 'theme_mode';

  final LocalStore _store;
  late final ApiClient apiClient;
  late final AuthApiService authApi;
  late final MacroApiService macroApi;

  String _baseUrl = ApiConfig.defaultBaseUrl;
  String? _token;
  UserProfile? _user;
  UserGoal? _activeGoal;
  ThemeMode _themeMode = ThemeMode.dark;
  final Map<String, double> _waterByDate = {};
  bool _isInitializing = true;
  int _dataRevision = 0;

  AppSession({LocalStore? store, http.Client? httpClient})
      : _store = store ?? createLocalStore() {
    apiClient = ApiClient(
      baseUrlProvider: () => _baseUrl,
      tokenProvider: () => _token,
      onUnauthorized: _handleUnauthorized,
      httpClient: httpClient,
    );
    authApi = AuthApiService(apiClient);
    macroApi = MacroApiService(apiClient);
  }

  String get baseUrl => _baseUrl;
  String? get token => _token;
  UserProfile? get user => _user;
  UserGoal? get activeGoal => _activeGoal;
  ThemeMode get themeMode => _themeMode;
  bool get isDarkMode => _themeMode == ThemeMode.dark;
  bool get isInitializing => _isInitializing;
  bool get isAuthenticated => _token != null && _user != null;
  int get dataRevision => _dataRevision;

  Future<void> initialize() async {
    try {
      final savedTheme = await _store.read(_themeKey);
      if (savedTheme == 'light') {
        _themeMode = ThemeMode.light;
      } else {
        _themeMode = ThemeMode.dark;
      }

      final todayKey = formatIsoDate(DateTime.now());
      final savedWater = await _store.read('water_$todayKey');
      if (savedWater != null) {
        _waterByDate[todayKey] = double.tryParse(savedWater) ?? 0.0;
      }

      final savedUrl = await _store.read(_baseUrlKey);
      if (savedUrl != null && savedUrl.trim().isNotEmpty) {
        _baseUrl = ApiConfig.normalize(savedUrl);
      }

      final savedToken = await _store.read(_tokenKey);
      if (savedToken != null && savedToken.isNotEmpty) {
        _token = savedToken;
        try {
          final me = await authApi.getMe();
          _user = me.user;
          _activeGoal = me.activeGoal;
        } catch (_) {
          _token = null;
          _user = null;
          _activeGoal = null;
          await _store.write(_tokenKey, null);
        }
      }
    } finally {
      _isInitializing = false;
      notifyListeners();
    }
  }

  Future<void> toggleTheme() async {
    _themeMode =
        _themeMode == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
    await _store.write(
      _themeKey,
      _themeMode == ThemeMode.dark ? 'dark' : 'light',
    );
    notifyListeners();
  }

  double waterLitersFor(DateTime date) {
    return _waterByDate[formatIsoDate(date)] ?? 0.0;
  }

  Future<void> addWater(DateTime date, double deltaLiters) async {
    final key = formatIsoDate(date);
    final current = _waterByDate[key] ?? 0.0;
    final next = (current + deltaLiters).clamp(0.0, 5.0);
    final rounded = (next * 100).round() / 100.0;
    _waterByDate[key] = rounded;
    await _store.write('water_$key', rounded.toStringAsFixed(2));
    notifyListeners();
  }

  Future<String> login(String email, String password) async {
    final res = await authApi.login(email: email, password: password);
    await _applyAuthResult(res);
    return res.message;
  }

  Future<String> register({
    required String firstName,
    required String lastName,
    required String email,
    required String password,
    String? gender,
    double? heightCm,
    double? weightKg,
    String? activityLevel,
    String? goalType,
  }) async {
    final res = await authApi.register(
      firstName: firstName,
      lastName: lastName,
      email: email,
      password: password,
      gender: gender,
      heightCm: heightCm,
      weightKg: weightKg,
      activityLevel: activityLevel,
      goalType: goalType,
    );
    await _applyAuthResult(res);
    return res.message;
  }

  Future<void> _applyAuthResult(AuthResult res) async {
    _token = res.token;
    _user = res.user;
    _activeGoal = res.activeGoal;
    _dataRevision++;
    await _store.write(_tokenKey, res.token);
    notifyListeners();
  }

  Future<void> logout() async {
    _token = null;
    _user = null;
    _activeGoal = null;
    _dataRevision++;
    await _store.write(_tokenKey, null);
    notifyListeners();
  }

  Future<void> setBaseUrl(String newUrl) async {
    final normalized = newUrl.trim().isEmpty
        ? ApiConfig.defaultBaseUrl
        : ApiConfig.normalize(newUrl);
    _baseUrl = normalized;
    await _store.write(
      _baseUrlKey,
      normalized == ApiConfig.defaultBaseUrl ? null : normalized,
    );
    notifyListeners();
  }

  void updateProfileSnapshot(UserProfile user, UserGoal? goal) {
    _user = user;
    _activeGoal = goal;
    _dataRevision++;
    notifyListeners();
  }

  void updateGoalSnapshot(UserGoal goal) {
    _activeGoal = goal;
    _dataRevision++;
    notifyListeners();
  }

  void notifyDataChanged() {
    _dataRevision++;
    notifyListeners();
  }

  void _handleUnauthorized() {
    if (_token != null) {
      logout();
    }
  }
}

class SessionScope extends InheritedNotifier<AppSession> {
  const SessionScope({
    super.key,
    required AppSession session,
    required super.child,
  }) : super(notifier: session);

  static AppSession of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<SessionScope>();
    assert(scope != null, 'No SessionScope found in widget tree');
    return scope!.notifier!;
  }

  static AppSession read(BuildContext context) {
    final element =
        context.getElementForInheritedWidgetOfExactType<SessionScope>();
    final scope = element?.widget as SessionScope?;
    assert(scope != null, 'No SessionScope found in widget tree');
    return scope!.notifier!;
  }
}
