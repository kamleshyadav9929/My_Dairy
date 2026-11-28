import 'package:shelf/shelf.dart';
import 'package:shelf_router/shelf_router.dart';
import '../config/env.dart';
import '../middleware/auth_middleware.dart';
import '../services/notification_service.dart';
import '../services/supabase_service.dart';
import '../utils/json_response.dart';

class PaymentRoutes {
  final SupabaseService? _supabase;
  final NotificationService _notificationService;
  final EnvConfig _env;

  PaymentRoutes(this._supabase, this._notificationService, this._env);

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
          .from('payments')
          .select('*, customers(id, amcu_customer_id, name, phone)')
          .order('date', ascending: false)
          .limit(200);
      return jsonOk({'payments': rows});
    } catch (e) {
      return jsonError('Failed to fetch payments', statusCode: 500, details: e);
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

      final date = (body['date'] ?? getLocalDate()).toString();
      final inserted = await client
          .from('payments')
          .insert({
            'customer_id': customerId,
            'amount': amount,
            'date': date,
            'payment_mode': body['payment_mode'] ?? 'CASH',
            'reference_no': body['reference_no'],
            'period_from': body['period_from'],
            'period_to': body['period_to'],
            'notes': body['notes'],
          })
          .select('*, customers(id, amcu_customer_id, name)')
          .single();

      await client.from('notifications').insert({
        'customer_id': customerId,
        'type': 'payment',
        'title': 'Payment Received',
        'message':
            'Payment of INR ${amount.toStringAsFixed(2)} via ${body['payment_mode'] ?? 'CASH'}',
        'amount': amount,
        'entry_date': date,
        'reference_id': toInt(inserted['id']),
      });

      await _notificationService.sendToCustomer(
        customerId: customerId,
        title: 'Payment Recorded',
        body: 'INR ${amount.toStringAsFixed(2)} paid (${body['payment_mode'] ?? 'CASH'})',
      );

      return jsonOk({'payment': inserted}, statusCode: 201);
    } catch (e) {
      return jsonError('Failed to create payment', statusCode: 500, details: e);
    }
  }

  Future<Response> _update(Request request, String id) async {
    final client = _supabase?.client;
    if (client == null) return jsonError('Database not configured', statusCode: 500);

    try {
      final body = await readJsonBody(request);
      final updates = <String, dynamic>{};
      for (final key in [
        'amount',
        'date',
        'payment_mode',
        'reference_no',
        'period_from',
        'period_to',
        'notes',
      ]) {
        if (body.containsKey(key)) updates[key] = body[key];
      }

      final updated = await client
          .from('payments')
          .update(updates)
          .eq('id', id)
          .select('*, customers(id, amcu_customer_id, name)')
          .single();
      return jsonOk({'payment': updated});
    } catch (e) {
      return jsonError('Failed to update payment', statusCode: 500, details: e);
    }
  }

  Future<Response> _delete(Request request, String id) async {
    final client = _supabase?.client;
    if (client == null) return jsonError('Database not configured', statusCode: 500);

    try {
      await client.from('payments').delete().eq('id', id);
      return jsonOk({'message': 'Payment deleted'});
    } catch (e) {
      return jsonError('Failed to delete payment', statusCode: 500, details: e);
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
          .from('payments')
          .select('*')
          .eq('customer_id', customerId)
          .order('date', ascending: false);
      return jsonOk({'payments': rows});
    } catch (e) {
      return jsonError('Failed to fetch payments', statusCode: 500, details: e);
    }
  }
}
