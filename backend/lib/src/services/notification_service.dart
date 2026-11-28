import 'dart:convert';
import 'package:http/http.dart' as http;
import 'supabase_service.dart';

class NotificationService {
  final SupabaseService? _supabase;
  static const _expoPushUrl = 'https://exp.host/--/api/v2/push/send';

  NotificationService(this._supabase);

  bool isExpoPushToken(String token) {
    return (token.startsWith('ExponentPushToken[') ||
            token.startsWith('ExpoPushToken[')) &&
        token.endsWith(']');
  }

  Future<Map<String, dynamic>> registerToken({
    required dynamic customerId,
    required String token,
    String? deviceInfo,
  }) async {
    final client = _supabase?.client;
    if (client == null) {
      return {'success': false, 'error': 'Supabase not configured'};
    }
    if (!isExpoPushToken(token)) {
      return {'success': false, 'error': 'Invalid Expo push token'};
    }

    await client.from('fcm_tokens').upsert({
      'customer_id': customerId,
      'token': token,
      'device_info': deviceInfo ?? 'mobile',
      'is_active': true,
      'updated_at': DateTime.now().toIso8601String(),
    }, onConflict: 'customer_id,token');

    return {'success': true};
  }

  Future<void> unregisterToken({
    required dynamic customerId,
    required String token,
  }) async {
    final client = _supabase?.client;
    if (client == null) return;
    await client
        .from('fcm_tokens')
        .update({
          'is_active': false,
          'updated_at': DateTime.now().toIso8601String(),
        })
        .eq('customer_id', customerId)
        .eq('token', token);
  }

  Future<Map<String, dynamic>> sendToCustomer({
    required dynamic customerId,
    required String title,
    required String body,
    Map<String, dynamic>? data,
  }) async {
    final client = _supabase?.client;
    if (client == null) return {'success': false, 'sent': 0};

    final rows = await client
        .from('fcm_tokens')
        .select('token')
        .eq('customer_id', customerId)
        .eq('is_active', true);

    final tokens = rows
        .map((r) => r['token']?.toString() ?? '')
        .where(isExpoPushToken)
        .toList();

    if (tokens.isEmpty) return {'success': true, 'sent': 0};
    return _dispatchExpoPush(tokens, title, body, data);
  }

  Future<Map<String, dynamic>> sendBroadcast({
    required String title,
    required String body,
    Map<String, dynamic>? data,
  }) async {
    final client = _supabase?.client;
    if (client == null) return {'success': false, 'sent': 0};

    final rows =
        await client.from('fcm_tokens').select('token').eq('is_active', true);

    final tokens = rows
        .map((r) => r['token']?.toString() ?? '')
        .where(isExpoPushToken)
        .toSet()
        .toList();

    if (tokens.isEmpty) return {'success': true, 'sent': 0};
    return _dispatchExpoPush(tokens, title, body, data);
  }

  Future<Map<String, dynamic>> _dispatchExpoPush(
    List<String> tokens,
    String title,
    String body,
    Map<String, dynamic>? data,
  ) async {
    var sent = 0;
    for (var i = 0; i < tokens.length; i += 100) {
      final chunk = tokens.sublist(i, i + 100 > tokens.length ? tokens.length : i + 100);
      final messages = chunk
          .map(
            (token) => {
              'to': token,
              'sound': 'default',
              'title': title,
              'body': body,
              if (data != null) 'data': data,
            },
          )
          .toList();

      final response = await http.post(
        Uri.parse(_expoPushUrl),
        headers: {
          'Accept': 'application/json',
          'Content-Type': 'application/json',
        },
        body: jsonEncode(messages),
      );
      if (response.statusCode >= 200 && response.statusCode < 300) {
        sent += chunk.length;
      }
    }
    return {'success': true, 'sent': sent};
  }
}
