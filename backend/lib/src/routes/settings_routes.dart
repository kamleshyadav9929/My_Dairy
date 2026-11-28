import 'package:shelf/shelf.dart';
import 'package:shelf_router/shelf_router.dart';
import '../config/env.dart';
import '../middleware/auth_middleware.dart';
import '../services/rate_service.dart';
import '../services/supabase_service.dart';
import '../utils/json_response.dart';

class SettingsRoutes {
  final SupabaseService? _supabase;
  final RateService _rateService;
  final EnvConfig _env;

  SettingsRoutes(this._supabase, this._rateService, this._env);

  Router get router {
    final r = Router();
    final auth = authenticateToken(_env.jwtSecret);
    final adminOnly = requireAdmin();
    Pipeline adminGuard() => const Pipeline().addMiddleware(auth).addMiddleware(adminOnly);

    r.get('/', adminGuard().addHandler(_getSettings));
    r.put('/', adminGuard().addHandler(_updateSettings));
    r.get('/rate-cards', adminGuard().addHandler(_getRateCards));
    r.post('/rate-cards', adminGuard().addHandler(_createRateCard));
    r.put('/rate-cards/<id>', (Request req, String id) => adminGuard().addHandler((r) => _updateRateCard(r, id))(req));
    r.delete('/rate-cards/<id>', (Request req, String id) => adminGuard().addHandler((r) => _deleteRateCard(r, id))(req));
    r.get('/password-reset-requests', adminGuard().addHandler(_getResetRequests));
    r.put('/password-reset-requests/<id>', (Request req, String id) => adminGuard().addHandler((r) => _dismissResetRequest(r, id))(req));

    return r;
  }

  Future<Response> _getSettings(Request request) async {
    final client = _supabase?.client;
    if (client == null) return jsonError('Database not configured', statusCode: 500);

    try {
      final rows = await client.from('settings').select('*');
      final map = <String, dynamic>{};
      for (final row in rows) {
        map[row['key'].toString()] = row['value'];
      }
      return jsonOk({'settings': map});
    } catch (e) {
      return jsonError('Failed to fetch settings', statusCode: 500, details: e);
    }
  }

  Future<Response> _updateSettings(Request request) async {
    final client = _supabase?.client;
    if (client == null) return jsonError('Database not configured', statusCode: 500);

    try {
      final body = await readJsonBody(request);
      final rawSettings = body['settings'] is Map
          ? Map<String, dynamic>.from(body['settings'] as Map)
          : body;

      for (final entry in rawSettings.entries) {
        await client.from('settings').upsert({
          'key': entry.key,
          'value': entry.value?.toString() ?? '',
          'updated_at': DateTime.now().toIso8601String(),
        }, onConflict: 'key');
      }
      _rateService.clearCache();
      return jsonOk({'message': 'Settings updated'});
    } catch (e) {
      return jsonError('Failed to update settings', statusCode: 500, details: e);
    }
  }

  Future<Response> _getRateCards(Request request) async {
    final client = _supabase?.client;
    if (client == null) return jsonError('Database not configured', statusCode: 500);

    try {
      final rows = await client
          .from('rate_cards')
          .select('*')
          .order('milk_type')
          .order('min_fat');
      return jsonOk({'rateCards': rows});
    } catch (e) {
      return jsonError('Failed to fetch rate cards', statusCode: 500, details: e);
    }
  }

  Future<Response> _createRateCard(Request request) async {
    final client = _supabase?.client;
    if (client == null) return jsonError('Database not configured', statusCode: 500);

    try {
      final body = await readJsonBody(request);
      final inserted = await client
          .from('rate_cards')
          .insert({
            'milk_type': body['milk_type'] ?? 'COW',
            'min_fat': body['min_fat'],
            'max_fat': body['max_fat'],
            'min_snf': body['min_snf'],
            'max_snf': body['max_snf'],
            'rate_per_litre': toDouble(body['rate_per_litre']),
            'is_active': body['is_active'] ?? true,
          })
          .select()
          .single();
      _rateService.clearCache();
      return jsonOk({'rateCard': inserted}, statusCode: 201);
    } catch (e) {
      return jsonError('Failed to create rate card', statusCode: 500, details: e);
    }
  }

  Future<Response> _updateRateCard(Request request, String id) async {
    final client = _supabase?.client;
    if (client == null) return jsonError('Database not configured', statusCode: 500);

    try {
      final body = await readJsonBody(request);
      final updates = <String, dynamic>{};
      for (final key in [
        'milk_type',
        'min_fat',
        'max_fat',
        'min_snf',
        'max_snf',
        'rate_per_litre',
        'is_active',
      ]) {
        if (body.containsKey(key)) updates[key] = body[key];
      }
      final updated = await client
          .from('rate_cards')
          .update(updates)
          .eq('id', id)
          .select()
          .single();
      _rateService.clearCache();
      return jsonOk({'rateCard': updated});
    } catch (e) {
      return jsonError('Failed to update rate card', statusCode: 500, details: e);
    }
  }

  Future<Response> _deleteRateCard(Request request, String id) async {
    final client = _supabase?.client;
    if (client == null) return jsonError('Database not configured', statusCode: 500);

    try {
      await client.from('rate_cards').delete().eq('id', id);
      _rateService.clearCache();
      return jsonOk({'message': 'Rate card deleted'});
    } catch (e) {
      return jsonError('Failed to delete rate card', statusCode: 500, details: e);
    }
  }

  Future<Response> _getResetRequests(Request request) async {
    final client = _supabase?.client;
    if (client == null) return jsonError('Database not configured', statusCode: 500);

    try {
      final rows = await client
          .from('password_reset_requests')
          .select('*')
          .order('created_at', ascending: false);
      return jsonOk({'requests': rows});
    } catch (e) {
      return jsonError('Failed to fetch reset requests', statusCode: 500, details: e);
    }
  }

  Future<Response> _dismissResetRequest(Request request, String id) async {
    final client = _supabase?.client;
    if (client == null) return jsonError('Database not configured', statusCode: 500);

    try {
      final body = await readJsonBody(request);
      await client
          .from('password_reset_requests')
          .update({'status': body['status'] ?? 'resolved'})
          .eq('id', id);
      return jsonOk({'message': 'Reset request updated'});
    } catch (e) {
      return jsonError('Failed to update reset request', statusCode: 500, details: e);
    }
  }
}
