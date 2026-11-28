import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../storage/local_storage.dart';

class ApiException implements Exception {
  final int statusCode;
  final String message;

  ApiException(this.statusCode, this.message);

  @override
  String toString() => message;
}

class ApiClient {
  static const String _envApiUrl = String.fromEnvironment('API_URL');

  static String get defaultBaseUrl {
    if (_envApiUrl.isNotEmpty) return _envApiUrl;
    if (kIsWeb) return 'http://localhost:5000/api';
    return 'http://10.0.2.2:5000/api';
  }

  Future<String> getBaseUrl() async {
    final custom = await LocalStorage.getApiUrl();
    if (custom != null && custom.trim().isNotEmpty) {
      return custom.trim().replaceAll(RegExp(r'/+$'), '');
    }
    return defaultBaseUrl;
  }

  Future<Map<String, String>> _headers({bool withAuth = true}) async {
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };
    if (withAuth) {
      final token = await LocalStorage.getToken();
      if (token != null && token.isNotEmpty) {
        headers['Authorization'] = 'Bearer $token';
      }
    }
    return headers;
  }

  Future<Map<String, dynamic>> get(
    String path, {
    Map<String, String>? query,
    bool withAuth = true,
  }) async {
    final base = await getBaseUrl();
    final uri = Uri.parse('$base$path').replace(queryParameters: query);
    final res = await http
        .get(uri, headers: await _headers(withAuth: withAuth))
        .timeout(const Duration(seconds: 15));
    return _decode(res);
  }

  Future<Map<String, dynamic>> post(
    String path, {
    Map<String, dynamic>? body,
    bool withAuth = true,
  }) async {
    final base = await getBaseUrl();
    final uri = Uri.parse('$base$path');
    final res = await http
        .post(
          uri,
          headers: await _headers(withAuth: withAuth),
          body: jsonEncode(body ?? {}),
        )
        .timeout(const Duration(seconds: 15));
    return _decode(res);
  }

  Future<Map<String, dynamic>> put(
    String path, {
    Map<String, dynamic>? body,
    bool withAuth = true,
  }) async {
    final base = await getBaseUrl();
    final uri = Uri.parse('$base$path');
    final res = await http
        .put(
          uri,
          headers: await _headers(withAuth: withAuth),
          body: jsonEncode(body ?? {}),
        )
        .timeout(const Duration(seconds: 15));
    return _decode(res);
  }

  Future<Map<String, dynamic>> delete(
    String path, {
    Map<String, dynamic>? body,
    bool withAuth = true,
  }) async {
    final base = await getBaseUrl();
    final uri = Uri.parse('$base$path');
    final res = await http
        .delete(
          uri,
          headers: await _headers(withAuth: withAuth),
          body: body != null ? jsonEncode(body) : null,
        )
        .timeout(const Duration(seconds: 15));
    return _decode(res);
  }

  Future<Uint8List> getBytes(String path, {Map<String, String>? query}) async {
    final base = await getBaseUrl();
    final uri = Uri.parse('$base$path').replace(queryParameters: query);
    final res = await http
        .get(uri, headers: await _headers(withAuth: true))
        .timeout(const Duration(seconds: 30));
    if (res.statusCode >= 200 && res.statusCode < 300) {
      return res.bodyBytes;
    }
    throw ApiException(res.statusCode, 'Download failed (${res.statusCode})');
  }

  Map<String, dynamic> _decode(http.Response res) {
    final bodyText = utf8.decode(res.bodyBytes);
    dynamic parsed;
    try {
      parsed = bodyText.isEmpty ? <String, dynamic>{} : jsonDecode(bodyText);
    } catch (_) {
      parsed = {'error': bodyText};
    }

    if (res.statusCode >= 200 && res.statusCode < 300) {
      if (parsed is Map<String, dynamic>) return parsed;
      return {'data': parsed};
    }

    final message = (parsed is Map && parsed['error'] != null)
        ? parsed['error'].toString()
        : 'Request failed (${res.statusCode})';
    throw ApiException(res.statusCode, message);
  }
}

final apiClient = ApiClient();
