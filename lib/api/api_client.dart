import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

class ApiException implements Exception {
  final String message;
  final int? statusCode;

  const ApiException(this.message, {this.statusCode});

  @override
  String toString() => message;
}

class ApiClient {
  final String Function() baseUrlProvider;
  final String? Function() tokenProvider;
  final VoidCallback? onUnauthorized;
  final http.Client _httpClient;

  ApiClient({
    required this.baseUrlProvider,
    required this.tokenProvider,
    this.onUnauthorized,
    http.Client? httpClient,
  }) : _httpClient = httpClient ?? http.Client();

  Map<String, String> _headers({bool includeAuth = true}) {
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };
    if (includeAuth) {
      final token = tokenProvider();
      if (token != null && token.isNotEmpty) {
        headers['Authorization'] = 'Bearer $token';
      }
    }
    return headers;
  }

  Uri _uri(String path, [Map<String, String?>? query]) {
    final base = baseUrlProvider();
    final full = path.startsWith('/') ? '$base$path' : '$base/$path';
    final parsed = Uri.parse(full);
    if (query == null || query.isEmpty) {
      return parsed;
    }
    final filtered = <String, String>{};
    query.forEach((k, v) {
      if (v != null && v.isNotEmpty) {
        filtered[k] = v;
      }
    });
    return filtered.isEmpty ? parsed : parsed.replace(queryParameters: filtered);
  }

  Future<dynamic> get(
    String path, {
    Map<String, String?>? query,
    bool auth = true,
  }) async {
    return _send(
      () => _httpClient.get(_uri(path, query), headers: _headers(includeAuth: auth)),
      notifyOn401: auth,
    );
  }

  Future<dynamic> post(
    String path, {
    Map<String, dynamic>? body,
    bool auth = true,
  }) async {
    return _send(
      () => _httpClient.post(
        _uri(path),
        headers: _headers(includeAuth: auth),
        body: jsonEncode(body ?? const {}),
      ),
      notifyOn401: auth,
    );
  }

  Future<dynamic> put(
    String path, {
    Map<String, dynamic>? body,
    bool auth = true,
  }) async {
    return _send(
      () => _httpClient.put(
        _uri(path),
        headers: _headers(includeAuth: auth),
        body: jsonEncode(body ?? const {}),
      ),
      notifyOn401: auth,
    );
  }

  Future<dynamic> delete(String path, {bool auth = true}) async {
    return _send(
      () => _httpClient.delete(_uri(path), headers: _headers(includeAuth: auth)),
      notifyOn401: auth,
    );
  }

  Future<dynamic> _send(
    Future<http.Response> Function() requestFn, {
    required bool notifyOn401,
  }) async {
    http.Response response;
    try {
      response = await requestFn().timeout(const Duration(seconds: 12));
    } on TimeoutException {
      throw ApiException(
        'Przekroczono czas oczekiwania na odpowiedź serwera (${baseUrlProvider()}).',
      );
    } catch (_) {
      throw ApiException(
        'Brak połączenia z API (${baseUrlProvider()}). Upewnij się, że kontenery Docker są uruchomione.',
      );
    }

    dynamic decoded;
    if (response.body.isNotEmpty) {
      try {
        decoded = jsonDecode(response.body);
      } catch (_) {
        decoded = null;
      }
    }

    if (response.statusCode >= 200 && response.statusCode < 300) {
      return decoded;
    }

    if (response.statusCode == 401 && notifyOn401) {
      onUnauthorized?.call();
    }

    String message = 'Wystąpił błąd serwera (HTTP ${response.statusCode}).';
    if (decoded is Map) {
      final serverMessage = decoded['message'] ?? decoded['detail'] ?? decoded['title'];
      if (serverMessage != null && serverMessage.toString().trim().isNotEmpty) {
        message = serverMessage.toString();
      }
    } else if (response.statusCode == 401) {
      message = 'Nieprawidłowe dane autoryzacji lub sesja wygasła.';
    }

    throw ApiException(message, statusCode: response.statusCode);
  }
}
