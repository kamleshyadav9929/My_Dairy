import 'package:bcrypt/bcrypt.dart';
import 'package:dart_jsonwebtoken/dart_jsonwebtoken.dart';
import 'package:shelf/shelf.dart';
import 'package:shelf_router/shelf_router.dart';
import '../config/env.dart';
import '../middleware/auth_middleware.dart';
import '../services/supabase_service.dart';
import '../utils/json_response.dart';

class CustomerPortalRoutes {
  final SupabaseService? _supabase;
  final EnvConfig _env;

  CustomerPortalRoutes(this._supabase, this._env);

  Router get router {
    final r = Router();
    final auth = authenticateToken(_env.jwtSecret);
    final customerOnly = authenticateCustomer();
    Pipeline guard() => const Pipeline().addMiddleware(auth).addMiddleware(customerOnly);

    r.post('/auth/login', _login);
    r.get('/me/summary', guard().addHandler(_getDashboard));
    r.get('/me/today-collection', guard().addHandler(_getTodayCollection));
    r.get('/me/last-days-collection', guard().addHandler(_getLastDaysCollection));
    r.get('/me/collection-trends', guard().addHandler(_getLastDaysCollection));
    r.get('/me/payments', guard().addHandler(_getPayments));
    r.get('/me/passbook', guard().addHandler(_getPassbook));
    r.get('/me/notifications', guard().addHandler(_getNotifications));
    r.get(
      '/me/notifications/unread-count',
      guard().addHandler(_getUnreadCount),
    );
    r.put(
      '/me/notifications/<id>/read',
      (Request req, String id) => guard().addHandler((r) => _markNotificationRead(r, id))(req),
    );
    r.put(
      '/me/notifications/read-all',
      guard().addHandler(_markAllNotificationsRead),
    );
    r.get('/me/profile', guard().addHandler(_getProfile));
    r.get('/news', guard().addHandler(_getNews));

    return r;
  }

  Future<Response> _login(Request request) async {
    final client = _supabase?.client;
    if (client == null) return jsonError('Database not configured', statusCode: 500);

    try {
      final body = await readJsonBody(request);
      final identifier = body['customerIdOrPhone']?.toString().trim() ?? '';
      final password = body['password']?.toString() ?? '';

      var customer = await client
          .from('customers')
          .select('*')
          .eq('amcu_customer_id', identifier)
          .eq('is_active', true)
          .maybeSingle();

      customer ??= await client
          .from('customers')
          .select('*')
          .eq('phone', identifier)
          .eq('is_active', true)
          .maybeSingle();

      if (customer == null) {
        return jsonError('Invalid credentials', statusCode: 401);
      }

      final hash = customer['password_hash']?.toString();
      final valid = (hash != null && hash.isNotEmpty)
          ? BCrypt.checkpw(password, hash)
          : password == '1234';

      if (!valid) {
        return jsonError('Invalid credentials', statusCode: 401);
      }

      final jwt = JWT({
        'id': customer['id'],
        'role': 'customer',
        'name': customer['name'],
      });
      final token = jwt.sign(
        SecretKey(_env.jwtSecret),
        expiresIn: const Duration(days: 30),
      );

      return jsonOk({
        'token': token,
        'customer': {
          'id': customer['id'],
          'name': customer['name'],
          'amcuId': customer['amcu_customer_id'],
          'phone': customer['phone'],
        },
      });
    } catch (e) {
      return jsonError('Login failed', statusCode: 500, details: e);
    }
  }

  Future<Response> _getDashboard(Request request) async {
    final client = _supabase?.client;
    if (client == null) return jsonError('Database not configured', statusCode: 500);
    final user = getAuthUser(request)!;

    try {
      final start = request.url.queryParameters['from'] ?? getFirstDayOfMonth();
      final end = request.url.queryParameters['to'] ?? getLocalDate();

      final entries = await client
          .from('milk_entries')
          .select('date, quantity_litre, amount, fat, snf')
          .eq('customer_id', user.id)
          .gte('date', start)
          .lte('date', end);

      final dates = <String>{};
      double totalQty = 0, totalAmount = 0, weightedFat = 0, weightedSnf = 0;
      for (final e in entries) {
        if (e['date'] != null) dates.add(e['date'].toString());
        final qty = toDouble(e['quantity_litre']);
        totalQty += qty;
        totalAmount += toDouble(e['amount']);
        weightedFat += toDouble(e['fat']) * qty;
        weightedSnf += toDouble(e['snf']) * qty;
      }

      return jsonOk({
        'pouringDays': dates.length,
        'totalMilkQty': totalQty,
        'totalAmount': totalAmount,
        'avgFat': totalQty > 0 ? weightedFat / totalQty : 0,
        'avgSnf': totalQty > 0 ? weightedSnf / totalQty : 0,
      });
    } catch (e) {
      return jsonError(
        'Failed to fetch dashboard stats',
        statusCode: 500,
        details: e,
      );
    }
  }

  Future<Response> _getTodayCollection(Request request) async {
    final client = _supabase?.client;
    if (client == null) return jsonError('Database not configured', statusCode: 500);
    final user = getAuthUser(request)!;

    try {
      final date = request.url.queryParameters['date'] ?? getLocalDate();
      final entries = await client
          .from('milk_entries')
          .select('shift, quantity_litre, fat, snf, rate_per_litre, amount')
          .eq('customer_id', user.id)
          .eq('date', date);

      Map<String, dynamic> calcShift(List<Map<String, dynamic>> list) {
        double qty = 0, amt = 0, fatWeighted = 0, fatQty = 0, snfWeighted = 0, snfQty = 0;
        for (final e in list) {
          final q = toDouble(e['quantity_litre']);
          final f = toDouble(e['fat']);
          final s = toDouble(e['snf']);
          qty += q;
          amt += toDouble(e['amount']);
          if (f > 0) {
            fatWeighted += f * q;
            fatQty += q;
          }
          if (s > 0) {
            snfWeighted += s * q;
            snfQty += q;
          }
        }
        return {
          'qty': double.parse(qty.toStringAsFixed(2)),
          'fat': double.parse((fatQty > 0 ? fatWeighted / fatQty : 0).toStringAsFixed(2)),
          'snf': double.parse((snfQty > 0 ? snfWeighted / snfQty : 0).toStringAsFixed(2)),
          'amount': double.parse(amt.toStringAsFixed(2)),
        };
      }

      final morning = entries.where((e) => e['shift'] == 'M').toList();
      final evening = entries.where((e) => e['shift'] == 'E').toList();

      return jsonOk({
        'date': date,
        'morning': calcShift(morning),
        'evening': calcShift(evening),
        'total': calcShift(entries),
      });
    } catch (e) {
      return jsonError(
        'Failed to fetch today collection',
        statusCode: 500,
        details: e,
      );
    }
  }

  Future<Response> _getLastDaysCollection(Request request) async {
    final client = _supabase?.client;
    if (client == null) return jsonError('Database not configured', statusCode: 500);
    final user = getAuthUser(request)!;

    try {
      final days = toInt(request.url.queryParameters['days'], 7);
      final from = getLocalDate(DateTime.now().subtract(Duration(days: days)));

      final entries = await client
          .from('milk_entries')
          .select('date, shift, milk_type, quantity_litre, fat, snf, rate_per_litre, amount')
          .eq('customer_id', user.id)
          .gte('date', from)
          .order('date', ascending: false);

      return jsonOk({'entries': entries});
    } catch (e) {
      return jsonError(
        'Failed to fetch collection trends',
        statusCode: 500,
        details: e,
      );
    }
  }

  Future<Response> _getPayments(Request request) async {
    final client = _supabase?.client;
    if (client == null) return jsonError('Database not configured', statusCode: 500);
    final user = getAuthUser(request)!;

    try {
      final payments = await client
          .from('payments')
          .select('*')
          .eq('customer_id', user.id)
          .order('date', ascending: false);
      return jsonOk({'payments': payments});
    } catch (e) {
      return jsonError('Failed to fetch payments', statusCode: 500, details: e);
    }
  }

  Future<Response> _getPassbook(Request request) async {
    final client = _supabase?.client;
    if (client == null) return jsonError('Database not configured', statusCode: 500);
    final user = getAuthUser(request)!;

    try {
      final from = request.url.queryParameters['from'];
      final to = request.url.queryParameters['to'];

      var entriesQ = client.from('milk_entries').select('*').eq('customer_id', user.id);
      var paymentsQ = client.from('payments').select('*').eq('customer_id', user.id);
      if (from != null) {
        entriesQ = entriesQ.gte('date', from);
        paymentsQ = paymentsQ.gte('date', from);
      }
      if (to != null) {
        entriesQ = entriesQ.lte('date', to);
        paymentsQ = paymentsQ.lte('date', to);
      }

      final entries = await entriesQ.order('date', ascending: false);
      final payments = await paymentsQ.order('date', ascending: false);

      double totalMilkAmount = 0, totalLitres = 0, totalPaid = 0;
      final transactions = <Map<String, dynamic>>[];

      for (final e in entries) {
        final amt = toDouble(e['amount']);
        totalMilkAmount += amt;
        totalLitres += toDouble(e['quantity_litre']);
        transactions.add({
          ...e,
          'type': 'milk',
          'credit': amt,
          'debit': 0,
        });
      }
      for (final p in payments) {
        final amt = toDouble(p['amount']);
        totalPaid += amt;
        transactions.add({
          ...p,
          'type': 'payment',
          'credit': 0,
          'debit': amt,
        });
      }

      transactions.sort(
        (a, b) => (b['date']?.toString() ?? '').compareTo(a['date']?.toString() ?? ''),
      );

      return jsonOk({
        'transactions': transactions,
        'summary': {
          'totalLitres': totalLitres,
          'totalMilkAmount': totalMilkAmount,
          'totalPaid': totalPaid,
          'balance': totalMilkAmount - totalPaid,
        },
      });
    } catch (e) {
      return jsonError('Failed to fetch passbook', statusCode: 500, details: e);
    }
  }

  Future<Response> _getNotifications(Request request) async {
    final client = _supabase?.client;
    if (client == null) return jsonError('Database not configured', statusCode: 500);
    final user = getAuthUser(request)!;

    try {
      final rows = await client
          .from('notifications')
          .select('*')
          .eq('customer_id', user.id)
          .order('created_at', ascending: false)
          .limit(50);
      return jsonOk({'notifications': rows});
    } catch (e) {
      return jsonError(
        'Failed to fetch notifications',
        statusCode: 500,
        details: e,
      );
    }
  }

  Future<Response> _getUnreadCount(Request request) async {
    final client = _supabase?.client;
    if (client == null) return jsonError('Database not configured', statusCode: 500);
    final user = getAuthUser(request)!;

    try {
      final rows = await client
          .from('notifications')
          .select('id')
          .eq('customer_id', user.id)
          .eq('is_read', false);
      return jsonOk({'unreadCount': rows.length});
    } catch (e) {
      return jsonError('Failed to fetch unread count', statusCode: 500, details: e);
    }
  }

  Future<Response> _markNotificationRead(Request request, String id) async {
    final client = _supabase?.client;
    if (client == null) return jsonError('Database not configured', statusCode: 500);
    final user = getAuthUser(request)!;

    try {
      await client
          .from('notifications')
          .update({'is_read': true})
          .eq('id', id)
          .eq('customer_id', user.id);
      return jsonOk({'success': true});
    } catch (e) {
      return jsonError('Failed to update notification', statusCode: 500, details: e);
    }
  }

  Future<Response> _markAllNotificationsRead(Request request) async {
    final client = _supabase?.client;
    if (client == null) return jsonError('Database not configured', statusCode: 500);
    final user = getAuthUser(request)!;

    try {
      await client
          .from('notifications')
          .update({'is_read': true})
          .eq('customer_id', user.id)
          .eq('is_read', false);
      return jsonOk({'success': true});
    } catch (e) {
      return jsonError('Failed to mark all read', statusCode: 500, details: e);
    }
  }

  Future<Response> _getProfile(Request request) async {
    final client = _supabase?.client;
    if (client == null) return jsonError('Database not configured', statusCode: 500);
    final user = getAuthUser(request)!;

    try {
      final customer = await client
          .from('customers')
          .select('id, amcu_customer_id, name, phone, village, default_milk_type, bank_account, ifsc_code, created_at')
          .eq('id', user.id)
          .single();
      return jsonOk({'customer': customer});
    } catch (e) {
      return jsonError('Failed to fetch profile', statusCode: 500, details: e);
    }
  }

  Future<Response> _getNews(Request request) async {
    final client = _supabase?.client;
    if (client == null) return jsonError('Database not configured', statusCode: 500);

    try {
      final rows = await client
          .from('news')
          .select('*')
          .eq('is_active', true)
          .order('created_at', ascending: false);
      return jsonOk({'news': rows});
    } catch (e) {
      return jsonError('Failed to fetch news', statusCode: 500, details: e);
    }
  }
}
