import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

class LocalStorage {
  static const _tokenKey = 'dairy_auth_token';
  static const _userKey = 'dairy_user_data';
  static const _themeKey = 'app_theme';
  static const _langKey = 'app_language';
  static const _apiUrlKey = 'custom_api_url';
  static const _slipsKey = 'dairy_milk_slips';

  static const _secure = FlutterSecureStorage();

  static Future<void> saveAuth(String token, Map<String, dynamic> user) async {
    final userJson = jsonEncode(user);
    if (kIsWeb) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_tokenKey, token);
      await prefs.setString(_userKey, userJson);
    } else {
      await _secure.write(key: _tokenKey, value: token);
      await _secure.write(key: _userKey, value: userJson);
    }
  }

  static Future<String?> getToken() async {
    if (kIsWeb) {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString(_tokenKey);
    }
    return _secure.read(key: _tokenKey);
  }

  static Future<Map<String, dynamic>?> getUser() async {
    String? raw;
    if (kIsWeb) {
      final prefs = await SharedPreferences.getInstance();
      raw = prefs.getString(_userKey);
    } else {
      raw = await _secure.read(key: _userKey);
    }
    if (raw == null || raw.isEmpty) return null;
    try {
      return Map<String, dynamic>.from(jsonDecode(raw) as Map);
    } catch (_) {
      return null;
    }
  }

  static Future<void> clearAuth() async {
    if (kIsWeb) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_tokenKey);
      await prefs.remove(_userKey);
    } else {
      await _secure.delete(key: _tokenKey);
      await _secure.delete(key: _userKey);
    }
  }

  static Future<void> setCache(String key, Object value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      'cache_$key',
      jsonEncode({
        'ts': DateTime.now().millisecondsSinceEpoch,
        'data': value,
      }),
    );
  }

  static Future<dynamic> getCache(String key) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('cache_$key');
    if (raw == null) return null;
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return decoded['data'];
    } catch (_) {
      return null;
    }
  }

  static Future<void> setThemeMode(String mode) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_themeKey, mode);
  }

  static Future<String?> getThemeMode() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_themeKey);
  }

  static Future<void> setLanguage(String code) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_langKey, code);
  }

  static Future<String?> getLanguage() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_langKey);
  }

  static Future<void> setApiUrl(String url) async {
    final prefs = await SharedPreferences.getInstance();
    if (url.trim().isEmpty) {
      await prefs.remove(_apiUrlKey);
    } else {
      await prefs.setString(_apiUrlKey, url.trim());
    }
  }

  static Future<String?> getApiUrl() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_apiUrlKey);
  }

  static Future<List<Map<String, dynamic>>> getSlips() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_slipsKey);
    if (raw == null) return [];
    try {
      final list = jsonDecode(raw) as List;
      return list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    } catch (_) {
      return [];
    }
  }

  static Future<void> saveSlips(List<Map<String, dynamic>> slips) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_slipsKey, jsonEncode(slips));
  }
}
