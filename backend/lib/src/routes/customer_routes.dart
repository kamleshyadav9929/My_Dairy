import 'package:bcrypt/bcrypt.dart';
import 'package:shelf/shelf.dart';
import 'package:shelf_router/shelf_router.dart';
import '../config/env.dart';
import '../middleware/auth_middleware.dart';
import '../services/supabase_service.dart';
import '../utils/json_response.dart';

class CustomerRoutes {
  final SupabaseService? _supabase;
  final EnvConfig _env;

  CustomerRoutes(this._supabase, this._env);

  Router get router {
    final r = Router();
    final auth = authenticateToken(_env.jwtSecret);
    final adminOnly = requireAdmin();

    r.get(
      '/',
      Pipeline().addMiddleware(auth).addMiddleware(adminOnly).addHandler(_list),
    );
    r.post(
      '/',
      Pipeline().addMiddleware(auth).addMiddleware(adminOnly).addHandler(_create),
    );
    r.get('/<id>', (Request req, String id) => const Pipeline().addMiddleware(auth).addHandler((r) => _getById(r, id))(req));
    r.put(
      '/<id>',
      (Request req, String id) => const Pipeline().addMiddleware(auth).addMiddleware(adminOnly).addHandler((r) => _update(r, id))(req),
    );
    r.delete(
      '/<id>',
      (Request req, String id) => const Pipeline().addMiddleware(auth).addMiddleware(adminOnly).addHandler((r) => _delete(r, id))(req),
    );
    r.get(
      '/<id>/summary',
      (Request req, String id) => const Pipeline().addMiddleware(auth).addHandler((r) => _getSummary(r, id))(req),
    );
    r.get(
      '/<id>/passbook',
      (Request req, String id) => const Pipeline().addMiddleware(auth).addHandler((r) => _getPassbook(r, id))(req),
    );

    return r;
  }

  Future<Response> _list(Request request) async {
    final client = _supabase?.client;
    if (client == null) return jsonError('Database not configured', statusCode: 500);

    try {
      final search = request.url.queryParameters['search']?.trim();
      final active = request.url.queryParameters['active'];

      var query = client.from('customers').select('*');
      if (active == 'true') {
        query = query.eq('is_active', true);
      } else if (active == 'false') {
        query = query.eq('is_active', false);
      }
      if (search != null && search.isNotEmpty) {
        query = query.or(
          'name.ilike.%$search%,amcu_customer_id.ilike.%$search%,phone.ilike.%$search%',
        );
      }

      final rows = await query.order('amcu_customer_id');
      return jsonOk({'customers': rows});
    } catch (e) {
      return jsonError('Failed to fetch customers', statusCode: 500, details: e);
    }
  }

  Future<Response> _create(Request request) async {
    final client = _supabase?.client;
    if (client == null) return jsonError('Database not configured', statusCode: 500);

    try {
      final body = await readJsonBody(request);
      final name = body['name']?.toString().trim() ?? '';
      final amcuId = body['amcu_customer_id']?.toString().trim() ?? '';
      if (name.isEmpty || amcuId.isEmpty) {
        return jsonError(
          'Name and AMCU Customer ID are required',
          statusCode: 400,
        );
      }

      final password = body['password']?.toString() ?? '1234';
      final hash = BCrypt.hashpw(password, BCrypt.gensalt());

      final inserted = await client
          .from('customers')
          .insert({
            'amcu_customer_id': amcuId,
            'name': name,
            'phone': body['phone'],
            'village': body['village'],
            'default_milk_type': body['default_milk_type'] ?? 'COW',
            'bank_account': body['bank_account'],
            'ifsc_code': body['ifsc_code'],
            'password_hash': hash,
            'is_active': body['is_active'] ?? true,
          })
          .select()
          .single();

      return jsonOk({'customer': inserted}, statusCode: 201);
    } catch (e) {
      return jsonError('Failed to create customer', statusCode: 500, details: e);
    }
  }

  Future<Response> _getById(Request request, String id) async {
    final client = _supabase?.client;
    if (client == null) return jsonError('Database not configured', statusCode: 500);
    final user = getAuthUser(request)!;
    if (!canAccessCustomerData(user, id)) {
      return jsonError('Access denied', statusCode: 403);
    }

    try {
      final row =
          await client.from('customers').select('*').eq('id', id).maybeSingle();
      if (row == null) return jsonError('Customer not found', statusCode: 404);
      return jsonOk({'customer': row});
    } catch (e) {
      return jsonError('Failed to fetch customer', statusCode: 500, details: e);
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
      for (final key in [
        'amcu_customer_id',
        'name',
        'phone',
        'village',
        'default_milk_type',
        'bank_account',
        'ifsc_code',
        'is_active',
      ]) {
        if (body.containsKey(key)) updates[key] = body[key];
      }
      if (body['password'] != null && body['password'].toString().isNotEmpty) {
        updates['password_hash'] =
            BCrypt.hashpw(body['password'].toString(), BCrypt.gensalt());
      }

      final updated = await client
          .from('customers')
          .update(updates)
          .eq('id', id)
          .select()
          .single();
      return jsonOk({'customer': updated});
    } catch (e) {
      return jsonError('Failed to update customer', statusCode: 500, details: e);
    }
  }

  Future<Response> _delete(Request request, String id) async {
    final client = _supabase?.client;
    if (client == null) return jsonError('Database not configured', statusCode: 500);

    try {
      await client.from('customers').delete().eq('id', id);
      return jsonOk({'message': 'Customer deleted'});
    } catch (e) {
      return jsonError('Failed to delete customer', statusCode: 500, details: e);
    }
  }

  Future<Response> _getSummary(Request request, String id) async {
    final client = _supabase?.client;
    if (client == null) return jsonError('Database not configured', statusCode: 500);
    final user = getAuthUser(request)!;
    if (!canAccessCustomerData(user, id)) {
      return jsonError('Access denied', statusCode: 403);
    }

    try {
      final from = request.url.queryParameters['from'] ?? getFirstDayOfMonth();
      final to = request.url.queryParameters['to'] ?? getLocalDate();

      final entries = await client
          .from('milk_entries')
          .select('quantity_litre, amount, fat, snf')
          .eq('customer_id', id)
          .gte('date', from)
          .lte('date', to);

      final payments = await client
          .from('payments')
          .select('amount')
          .eq('customer_id', id)
          .gte('date', from)
          .lte('date', to);

      double totalQty = 0, totalEarned = 0, totalPaid = 0;
      for (final e in entries) {
        totalQty += toDouble(e['quantity_litre']);
        totalEarned += toDouble(e['amount']);
      }
      for (final p in payments) {
        totalPaid += toDouble(p['amount']);
      }

      return jsonOk({
        'summary': {
          'totalLitres': totalQty,
          'totalEarned': totalEarned,
          'totalPaid': totalPaid,
          'balance': totalEarned - totalPaid,
          'entryCount': entries.length,
        },
      });
    } catch (e) {
      return jsonError('Failed to fetch summary', statusCode: 500, details: e);
    }
  }

  Future<Response> _getPassbook(Request request, String id) async {
    final client = _supabase?.client;
    if (client == null) return jsonError('Database not configured', statusCode: 500);
    final user = getAuthUser(request)!;
    if (!canAccessCustomerData(user, id)) {
      return jsonError('Access denied', statusCode: 403);
    }

    try {
      final from = request.url.queryParameters['from'];
      final to = request.url.queryParameters['to'];

      var entriesQuery = client
          .from('milk_entries')
          .select('*')
          .eq('customer_id', id);
      var paymentsQuery = client
          .from('payments')
          .select('*')
          .eq('customer_id', id);

      if (from != null) {
        entriesQuery = entriesQuery.gte('date', from);
        paymentsQuery = paymentsQuery.gte('date', from);
      }
      if (to != null) {
        entriesQuery = entriesQuery.lte('date', to);
        paymentsQuery = paymentsQuery.lte('date', to);
      }

      final entries = await entriesQuery.order('date', ascending: false);
      final payments = await paymentsQuery.order('date', ascending: false);

      return jsonOk({
        'entries': entries,
        'payments': payments,
      });
    } catch (e) {
      return jsonError('Failed to fetch passbook', statusCode: 500, details: e);
    }
  }
}
