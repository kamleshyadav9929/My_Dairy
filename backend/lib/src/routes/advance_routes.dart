import 'package:shelf/shelf.dart';
import 'package:shelf_router/shelf_router.dart';
import '../config/env.dart';
import '../middleware/auth_middleware.dart';
import '../services/supabase_service.dart';
import '../utils/json_response.dart';

class AdvanceRoutes {
  final SupabaseService? _supabase;
  final EnvConfig _env;

  AdvanceRoutes(this._supabase, this._env);

  Router get router {
    final r = Router();
    final auth = authenticateToken(_env.jwtSecret);
    final adminOnly = requireAdmin();
    Pipeline adminGuard() => const Pipeline().addMiddleware(auth).addMiddleware(adminOnly);

    r.get('/', adminGuard().addHandler(_list));
    r.post('/', adminGuard().addHandler(_create));
    r.put('/<id>', (Request req, String id) => adminGuard().addHandler((r) => _update(r, id))(req));
    r.delete('/<id>', (Request req, String id) => adminGuard().addHandler((r) => _delete(r, id))(req));
    r.get('/customer/<customerId>', (Request req, String customerId) => const Pipeline().addMiddleware(auth).addHandler((r) => _byCustomer(r, customerId))(req));

    return r;
  }

  Future<Response> _list(Request request) async {
    final client = _supabase?.client;
    if (client == null) return jsonError('Database not configured', statusCode: 500);

    try {
      final rows = await client
          .from('advances')
          .select('*, customers(id, amcu_customer_id, name)')
          .order('date', ascending: false);
      return jsonOk({'advances': rows});
    } catch (e) {
      return jsonError('Failed to fetch advances', statusCode: 500, details: e);
    }
  }

  Future<Response> _create(Request request) async {
    final client = _supabase?.client;
    if (client == null) return jsonError('Database not configured', statusCode: 500);

    try {
      final body = await readJsonBody(request);
      final customerId = body['customer_id'];
      final amount = toDouble(body['amount']);
      if (customerId == null || amount <= 0) {
        return jsonError('Valid customer_id and amount required', statusCode: 400);
      }

      final inserted = await client
          .from('advances')
          .insert({
            'customer_id': customerId,
            'amount': amount,
            'date': body['date'] ?? getLocalDate(),
            'note': body['note'],
            'status': body['status'] ?? 'active',
            'utilized_amount': toDouble(body['utilized_amount']),
          })
          .select('*, customers(id, amcu_customer_id, name)')
          .single();

      return jsonOk({'advance': inserted}, statusCode: 201);
    } catch (e) {
      return jsonError('Failed to create advance', statusCode: 500, details: e);
    }
  }

  Future<Response> _update(Request request, String id) async {
    final client = _supabase?.client;
    if (client == null) return jsonError('Database not configured', statusCode: 500);

    try {
      final body = await readJsonBody(request);
      final updates = <String, dynamic>{
        'updated_at': DateTime.now().toIso8601String(),
      };
      for (final key in ['amount', 'date', 'note', 'status', 'utilized_amount']) {
        if (body.containsKey(key)) updates[key] = body[key];
      }

      final updated = await client
          .from('advances')
          .update(updates)
          .eq('id', id)
          .select('*, customers(id, amcu_customer_id, name)')
          .single();
      return jsonOk({'advance': updated});
    } catch (e) {
      return jsonError('Failed to update advance', statusCode: 500, details: e);
    }
  }

  Future<Response> _delete(Request request, String id) async {
    final client = _supabase?.client;
    if (client == null) return jsonError('Database not configured', statusCode: 500);

    try {
      await client.from('advances').delete().eq('id', id);
      return jsonOk({'message': 'Advance deleted'});
    } catch (e) {
      return jsonError('Failed to delete advance', statusCode: 500, details: e);
    }
  }

  Future<Response> _byCustomer(Request request, String customerId) async {
    final client = _supabase?.client;
    if (client == null) return jsonError('Database not configured', statusCode: 500);
    final user = getAuthUser(request)!;
    if (!canAccessCustomerData(user, customerId)) {
      return jsonError('Access denied', statusCode: 403);
    }

    try {
      final rows = await client
          .from('advances')
          .select('*')
          .eq('customer_id', customerId)
          .order('date', ascending: false);

      double activeBalance = 0;
      for (final a in rows) {
        if (a['status'] == 'active') {
          activeBalance += toDouble(a['amount']) - toDouble(a['utilized_amount']);
        }
      }
      return jsonOk({'advances': rows, 'activeBalance': activeBalance});
    } catch (e) {
      return jsonError('Failed to fetch customer advances', statusCode: 500, details: e);
    }
  }
}
