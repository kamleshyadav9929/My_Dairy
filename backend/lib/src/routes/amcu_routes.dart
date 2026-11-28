import 'dart:async';
import 'dart:convert';
import 'package:shelf/shelf.dart';
import 'package:shelf_router/shelf_router.dart';
import '../config/env.dart';
import '../middleware/auth_middleware.dart';
import '../services/amcu_service.dart';
import '../services/supabase_service.dart';
import '../utils/json_response.dart';

class AmcuRoutes {
  final SupabaseService? _supabase;
  final AmcuService _amcuService;
  final EnvConfig _env;

  AmcuRoutes(this._supabase, this._amcuService, this._env);

  Router get router {
    final r = Router();
    final auth = authenticateToken(_env.jwtSecret);
    final adminOnly = requireAdmin();
    Pipeline adminGuard() => const Pipeline().addMiddleware(auth).addMiddleware(adminOnly);

    r.get('/events', _events);
    r.get('/status', adminGuard().addHandler(_status));
    r.get('/logs', adminGuard().addHandler(_logs));
    r.post('/simulate', adminGuard().addHandler(_simulate));

    return r;
  }

  Response _events(Request request) {
    final controller = StreamController<List<int>>();

    void sendEvent(String event, Map<String, dynamic> data) {
      if (!controller.isClosed) {
        controller.add(utf8.encode('event: $event\ndata: ${jsonEncode(data)}\n\n'));
      }
    }

    sendEvent('status', _amcuService.getStatus());

    final sub = _amcuService.events.listen((evt) {
      sendEvent(evt.type, evt.payload);
    });

    final heartbeat = Timer.periodic(const Duration(seconds: 25), (_) {
      if (!controller.isClosed) {
        controller.add(utf8.encode(': ping\n\n'));
      }
    });

    controller.onCancel = () {
      heartbeat.cancel();
      sub.cancel();
    };

    return Response.ok(
      controller.stream,
      headers: {
        'content-type': 'text/event-stream',
        'cache-control': 'no-cache',
        'connection': 'keep-alive',
      },
      context: {'shelf.io.buffer_output': false},
    );
  }

  Response _status(Request request) {
    return jsonOk({'status': _amcuService.getStatus()});
  }

  Future<Response> _logs(Request request) async {
    final client = _supabase?.client;
    if (client == null) return jsonError('Database not configured', statusCode: 500);

    try {
      final rows = await client
          .from('amcu_logs')
          .select('*')
          .order('created_at', ascending: false)
          .limit(100);
      return jsonOk({'logs': rows});
    } catch (e) {
      return jsonError('Failed to fetch AMCU logs', statusCode: 500, details: e);
    }
  }

  Future<Response> _simulate(Request request) async {
    try {
      final body = await readJsonBody(request);
      final customerId = (body['customerId'] ?? body['amcuId'] ?? '').toString().trim();
      final qty = toDouble(body['quantity']);
      final fat = toDouble(body['fat']);
      final snf = toDouble(body['snf']);

      if (customerId.isEmpty || qty <= 0) {
        return jsonError('customerId and positive quantity required', statusCode: 400);
      }

      final entry = await _amcuService.simulateEntry(
        customerId: customerId,
        quantity: qty,
        fat: fat,
        snf: snf,
        milkType: (body['milkType'] ?? 'COW').toString(),
        shift: (body['shift'] ?? 'M').toString(),
      );

      return jsonOk({'entry': entry}, statusCode: 201);
    } on ArgumentError catch (e) {
      return jsonError(e.message.toString(), statusCode: 404);
    } on StateError catch (e) {
      return jsonError(e.message, statusCode: 400);
    } catch (e) {
      return jsonError('Failed to simulate AMCU entry', statusCode: 500, details: e);
    }
  }
}
