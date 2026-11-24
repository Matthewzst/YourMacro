import 'package:dio/dio.dart';

class AuthResult {
  final bool success;
  final String? name;
  final String? email;
  final String? token;
  final String? errorMessage;

  const AuthResult({
    required this.success,
    this.name,
    this.email,
    this.token,
    this.errorMessage,
  });
}

class AuthApiService{
  final Dio _dio;

  AuthApiService({String baseUrl = 'http://10.0.2.2:5000'})
    : _dio = Dio(BaseOptions(
                    baseUrl: baseUrl,
                    connectTimeout: const Duration(seconds: 10),
                    receiveTimeout: const Duration(seconds: 10),
                    headers: {
                      'Content-Type': 'application/json',
                      'Accept': 'application/json',
                    },
                  ),
    );
  
  Future<AuthResult> register({
    required String name,
    required String email,
    required String password,
  }) async {
    try {
      final response = await _dio.post(
        '/api/auth/register',
        data: {
          'name': name,
          'email': email,
          'password': password,
        },
      );

      if (response.statusCode == 200) {
        final data = response.data;
        return AuthResult(
          success: true,
          name: data['name'],
          email: data['email'],
          token: data['token'],
        );
      } else {
        return AuthResult(
          success: false,
          errorMessage: 'Registration failed with status code ${response.statusCode}',
        );
      }
    } catch (e) {
      return AuthResult(
        success: false,
        errorMessage: e.toString(),
      );
    }
  }

  Future<AuthResult> login({
    required String email,
    required String password,
  }) async {
    try {
      final response = await _dio.post(
        '/api/auth/login',
        data: {
          'email': email,
          'password': password,
        },
      );

      if (response.statusCode == 200) {
        final data = response.data;
        return AuthResult(
          success: true,
          name: data['name'],
          email: data['email'],
          token: data['token'],
        );
      } else {
        return AuthResult(
          success: false,
          errorMessage: 'Login failed with status code ${response.statusCode}',
        );
      }
    } catch (e) {
      return AuthResult(
        success: false,
        errorMessage: e.toString(),
      );
    }
  }

  AuthResult _mapDioError(DioException e, {required String fallback}){
    final statusCode = e.response?.statusCode;
    final serverMessage = e.response?.data is Map<String, dynamic>
        ? e.response?.data['message'] as String?
        : null;
    
    if(statusCode == 400){
      return AuthResult(success: false, errorMessage: serverMessage ?? 'Bad request');
    } else if(statusCode == 401){
      return AuthResult(success: false, errorMessage: serverMessage ?? 'Unauthorized');
    } else if(statusCode == 404){
      return AuthResult(success: false, errorMessage: serverMessage ?? 'Not found');
    } else if(statusCode == 409){
      return AuthResult(success: false, errorMessage: serverMessage ?? 'Conflict user exists');
    } else if(statusCode == 500){
      return AuthResult(success: false, errorMessage: serverMessage ?? 'Internal server error');
    } else {
      return AuthResult(success: false, errorMessage: fallback);
    }
  }
}