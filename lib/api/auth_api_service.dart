import 'package:your_macro/api/api_client.dart';
import 'package:your_macro/models/macro_models.dart';

class AuthResult {
  final String token;
  final UserProfile user;
  final UserGoal? activeGoal;
  final String message;

  const AuthResult({
    required this.token,
    required this.user,
    required this.activeGoal,
    required this.message,
  });

  factory AuthResult.fromJson(Map<String, dynamic> json) {
    return AuthResult(
      token: json['token']?.toString() ?? '',
      user: UserProfile.fromJson(
        Map<String, dynamic>.from(json['user'] as Map? ?? {}),
      ),
      activeGoal: json['activeGoal'] is Map
          ? UserGoal.fromJson(
              Map<String, dynamic>.from(json['activeGoal'] as Map),
            )
          : null,
      message: json['message']?.toString() ?? 'Zalogowano pomyślnie.',
    );
  }
}

class AuthApiService {
  final ApiClient _client;

  const AuthApiService(this._client);

  Future<AuthResult> login({
    required String email,
    required String password,
  }) async {
    final data = await _client.post(
      '/api/auth/login',
      auth: false,
      body: {
        'email': email.trim(),
        'password': password,
      },
    );
    return AuthResult.fromJson(Map<String, dynamic>.from(data as Map));
  }

  Future<AuthResult> register({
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
    final data = await _client.post(
      '/api/auth/register',
      auth: false,
      body: {
        'firstName': firstName.trim(),
        'lastName': lastName.trim(),
        'email': email.trim(),
        'password': password,
        'gender': gender,
        'heightCm': heightCm,
        'weightKg': weightKg,
        'activityLevel': activityLevel,
        'goalType': goalType,
      },
    );
    return AuthResult.fromJson(Map<String, dynamic>.from(data as Map));
  }

  Future<({UserProfile user, UserGoal? activeGoal})> getMe() async {
    final data = await _client.get('/api/auth/me');
    final map = Map<String, dynamic>.from(data as Map);
    final user = UserProfile.fromJson(
      Map<String, dynamic>.from(map['user'] as Map? ?? {}),
    );
    final goal = map['activeGoal'] is Map
        ? UserGoal.fromJson(Map<String, dynamic>.from(map['activeGoal'] as Map))
        : null;
    return (user: user, activeGoal: goal);
  }
}
