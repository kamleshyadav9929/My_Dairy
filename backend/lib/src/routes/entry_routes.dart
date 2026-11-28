import 'package:shelf/shelf.dart';
import 'package:shelf_router/shelf_router.dart';
import '../config/env.dart';
import '../middleware/auth_middleware.dart';
import '../services/notification_service.dart';
import '../services/pdf_service.dart';
import '../services/rate_service.dart';
import '../services/supabase_service.dart';
import '../utils/json_response.dart';

class EntryRoutes {
  final SupabaseService? _supabase;
  final RateService _rateService;
  final PdfService _pdfService;
  final NotificationService _notificationService;
  final EnvConfig _env;

  EntryRoutes(
    this._supabase,
    this._rateService,
    this._pdfService,
    this._notificationService,
    this._env,
  );

  Router get router {
    final r = Router();
    final auth = authenticateToken(_env.jwtSecret);
    final adminOnly = requireAdmin();
    Pipeline adminGuard() => const Pipeline().addMiddleware(auth).addMiddleware(adminOnly);

    r.get('/', adminGuard().addHandler(_list));
    r.get('/today', adminGuard().addHandler(_today));
    r.post('/', adminGuard().addHandler(_create));
    r.put('/<id>', (Request req, String id) => adminGuard().addHandler((r) => _update(r, id))(req));
    r.delete('/<id>', (Request req, String id) => adminGuard().addHandler((r) => _delete(r, id))(req));
    r.get('/export/csv', adminGuard().addHandler(_exportCsv));
    r.get('/export/pdf', adminGuard().addHandler(_exportPdf));
    r.get('/customer/<customerId>', (Request req, String customerId) => const Pipeline().addMiddleware(auth).addHandler((r) => _byCustomer(r, customerId))(req));

    return r;
  }

  Future<Response> _list(Request request) async {
    final client = _supabase?.client;
    if (client == null) return jsonError('Database not configured', statusCode: 500);

    try {
      final date = request.url.queryParameters['date'];
      final from = request.url.queryParameters['from'];
      final to = request.url.queryParameters['to'];
      final shift = request.url.queryParameters['shift'];
      final limit = toInt(request.url.queryParameters['limit'], 200);

      var query = client
          .from('milk_entries')
          .select('*, customers(id, amcu_customer_id, name, phone)');

      if (date != null && date.isNotEmpty) query = query.eq('date', date);
      if (from != null && from.isNotEmpty) query = query.gte('date', from);
      if (to != null && to.isNotEmpty) query = query.lte('date', to);
      if (shift != null && shift.isNotEmpty) query = query.eq('shift', shift);

      final rows = await query
          .order('date', ascending: false)
          .order('created_at', ascending: false)
          .limit(limit);

      return jsonOk({'entries': rows});
    } catch (e) {
      return jsonError('Failed to fetch entries', statusCode: 500, details: e);
    }
  }

  Future<Response> _today(Request request) async {
    final client = _supabase?.client;
    if (client == null) return jsonError('Database not configured', statusCode: 500);

    try {
      final today = request.url.queryParameters['date'] ?? getLocalDate();
      final entries = await client
          .from('milk_entries')
          .select('*, customers(id, amcu_customer_id, name)')
          .eq('date', today);

      double totalQty = 0, totalAmount = 0, fatSum = 0, snfSum = 0;
      for (final e in entries) {
        final q = toDouble(e['quantity_litre']);
        totalQty += q;
        totalAmount += toDouble(e['amount']);
        fatSum += toDouble(e['fat']) * q;
        snfSum += toDouble(e['snf']) * q;
      }

      return jsonOk({
        'date': today,
        'count': entries.length,
        'totalLitres': totalQty,
        'totalAmount': totalAmount,
        'avgFat': totalQty > 0 ? fatSum / totalQty : 0,
        'avgSnf': totalQty > 0 ? snfSum / totalQty : 0,
        'entries': entries,
      });
    } catch (e) {
      return jsonError('Failed to fetch today stats', statusCode: 500, details: e);
    }
  }

  Future<Response> _create(Request request) async {
    final client = _supabase?.client;
    if (client == null) return jsonError('Database not configured', statusCode: 500);

    try {
      final body = await readJsonBody(request);
      final customerId = body['customer_id'];
      final qty = toDouble(body['quantity_litre']);
      final fat = toDouble(body['fat']);
      final snf = toDouble(body['snf']);
      final milkType = (body['milk_type'] ?? 'COW').toString();
      final shift = (body['shift'] ?? 'M').toString();
      final date = (body['date'] ?? getLocalDate()).toString();

      if (customerId == null || qty <= 0) {
        return jsonError('Valid customer_id and quantity_litre required', statusCode: 400);
      }

      var rate = toDouble(body['rate_per_litre']);
      if (rate <= 0) {
        rate = await _rateService.calculateRate(milkType, fat, snf);
      }
      final amount = body['amount'] != null
          ? toDouble(body['amount'])
          : _rateService.calculateAmount(qty, rate);

      final inserted = await client
          .from('milk_entries')
          .insert({
            'customer_id': customerId,
            'date': date,
            'time': body['time'],
            'shift': shift,
            'milk_type': milkType,
            'quantity_litre': qty,
            'fat': fat,
            'snf': snf,
            'rate_per_litre': rate,
            'amount': amount,
            'source': body['source'] ?? 'MANUAL',
            'notes': body['notes'],
          })
          .select('*, customers(id, amcu_customer_id, name)')
          .single();

      await client.from('notifications').insert({
        'customer_id': customerId,
        'type': 'entry',
        'title': 'Milk Collection Recorded',
        'message':
            '${qty.toStringAsFixed(2)}L $milkType • INR ${amount.toStringAsFixed(2)}',
        'amount': amount,
        'entry_date': date,
        'reference_id': toInt(inserted['id']),
      });

      await _notificationService.sendToCustomer(
        customerId: customerId,
        title: 'Milk Collection Recorded',
        body: '${qty.toStringAsFixed(2)}L • INR ${amount.toStringAsFixed(2)}',
      );

      return jsonOk({'entry': inserted}, statusCode: 201);
    } catch (e) {
      return jsonError('Failed to create entry', statusCode: 500, details: e);
    }
  }

  Future<Response> _update(Request request, String id) async {
    final client = _supabase?.client;
    if (client == null) return jsonError('Database not configured', statusCode: 500);

    try {
      final body = await readJsonBody(request);
      final updates = <String, dynamic>{};
      for (final key in [
        'date',
        'time',
        'shift',
        'milk_type',
        'quantity_litre',
        'fat',
        'snf',
        'rate_per_litre',
        'amount',
        'notes',
      ]) {
        if (body.containsKey(key)) updates[key] = body[key];
      }

      final updated = await client
          .from('milk_entries')
          .update(updates)
          .eq('id', id)
          .select('*, customers(id, amcu_customer_id, name)')
          .single();

      return jsonOk({'entry': updated});
    } catch (e) {
      return jsonError('Failed to update entry', statusCode: 500, details: e);
    }
  }

  Future<Response> _delete(Request request, String id) async {
    final client = _supabase?.client;
    if (client == null) return jsonError('Database not configured', statusCode: 500);

    try {
      await client.from('milk_entries').delete().eq('id', id);
      return jsonOk({'message': 'Entry deleted'});
    } catch (e) {
      return jsonError('Failed to delete entry', statusCode: 500, details: e);
    }
  }

  Future<Response> _exportCsv(Request request) async {
    final client = _supabase?.client;
    if (client == null) return jsonError('Database not configured', statusCode: 500);

    try {
      final date = request.url.queryParameters['date'] ?? getLocalDate();
      final rows = await client
          .from('milk_entries')
          .select('*, customers(amcu_customer_id, name)')
          .eq('date', date)
          .order('created_at');

      final buffer = StringBuffer(
        'Date,AMCU ID,Customer,Shift,Type,Qty (L),Fat,SNF,Rate,Amount\n',
      );
      for (final e in rows) {
        final c = e['customers'] as Map? ?? {};
        buffer.writeln(
          '${e['date']},${c['amcu_customer_id'] ?? ''},"${c['name'] ?? ''}",${e['shift']},${e['milk_type']},${e['quantity_litre']},${e['fat']},${e['snf']},${e['rate_per_litre']},${e['amount']}',
        );
      }

      return Response.ok(
        buffer.toString(),
        headers: {
          'content-type': 'text/csv; charset=utf-8',
          'content-disposition': 'attachment; filename="entries-$date.csv"',
        },
      );
    } catch (e) {
      return jsonError('Failed to export CSV', statusCode: 500, details: e);
    }
  }

  Future<Response> _exportPdf(Request request) async {
    final client = _supabase?.client;
    if (client == null) return jsonError('Database not configured', statusCode: 500);

    try {
      final date = request.url.queryParameters['date'] ?? getLocalDate();
      final rows = await client
          .from('milk_entries')
          .select('*, customers(amcu_customer_id, name)')
          .eq('date', date)
          .order('created_at');
      final settings = await _rateService.loadSettings();

      final bytes = await _pdfService.generateDailyReport(
        date: date,
        entries: List<Map<String, dynamic>>.from(rows),
        settings: settings,
      );

      return Response.ok(
        bytes,
        headers: {
          'content-type': 'application/pdf',
          'content-disposition': 'attachment; filename="daily-report-$date.pdf"',
        },
      );
    } catch (e) {
      return jsonError('Failed to export PDF', statusCode: 500, details: e);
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
          .from('milk_entries')
          .select('*')
          .eq('customer_id', customerId)
          .order('date', ascending: false);
      return jsonOk({'entries': rows});
    } catch (e) {
      return jsonError('Failed to fetch entries', statusCode: 500, details: e);
    }
  }
}
