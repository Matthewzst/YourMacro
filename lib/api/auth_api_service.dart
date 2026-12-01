import 'dart:convert';
import 'package:http/http.dart' as http;

class AuthApiService{
  final String baseUrl;

  AuthApiService({required this.baseUrl});

  Future<({bool ok, String message})> register(String name,String email, String password) async {
    final uri = Uri.parse('$baseUrl/api/auth/register');
    final response = await http.post(
      uri,
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'name':name, 'email':email, 'password': password}),
    );
    final body = _decodeJson(response.body);
    if(response.statusCode == 200){
      return (ok: true, message: body['message']?.toString() ?? 'Registration successful');
    }
    return (ok: false, message: body['message']?.toString() ?? body['detail']?.toString() ?? 'Registration failed');
  }

  Future<({bool ok, String message})> login(String email, String password) async {
    final uri = Uri.parse('$baseUrl/api/auth/login');
    final response = await http.post(
      uri,
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'email':email, 'password': password}),
    );
    final body = _decodeJson(response.body);
    if(response.statusCode == 200){
      return (ok: true, message: body['message']?.toString() ?? 'Login successful');
    }
    return (ok: false, message: body['message']?.toString() ?? body['detail']?.toString() ?? 'Login failed');
  }

  Map<String, dynamic> _decodeJson(String rawBody){
    try{
      final decoded = jsonDecode(rawBody);
      return decoded is Map<String, dynamic> ? decoded : {};
    } catch (_) {
      return {};
    }
  }
}
