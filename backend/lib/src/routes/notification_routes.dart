import 'package:shelf/shelf.dart';
import 'package:shelf_router/shelf_router.dart';
import '../config/env.dart';
import '../middleware/auth_middleware.dart';
import '../services/notification_service.dart';
import '../utils/json_response.dart';

class NotificationRoutes {
  final NotificationService _notificationService;
  final EnvConfig _env;

  NotificationRoutes(this._notificationService, this._env);

  Router get router {
    final r = Router();
    final auth = authenticateToken(_env.jwtSecret);
    final adminOnly = requireAdmin();
    final customerOnly = authenticateCustomer();

    r.post(
      '/register',
      Pipeline().addMiddleware(auth).addMiddleware(customerOnly).addHandler(_register),
    );
    r.delete(
      '/unregister',
      Pipeline().addMiddleware(auth).addMiddleware(customerOnly).addHandler(_unregister),
    );
    r.post(
      '/send',
      Pipeline().addMiddleware(auth).addMiddleware(adminOnly).addHandler(_send),
    );
    r.post(
      '/broadcast',
      Pipeline().addMiddleware(auth).addMiddleware(adminOnly).addHandler(_broadcast),
    );
    r.post(
      '/test',
      Pipeline().addMiddleware(auth).addMiddleware(adminOnly).addHandler(_send),
    );

    return r;
  }

  Future<Response> _register(Request request) async {
    final user = getAuthUser(request)!;
    final body = await readJsonBody(request);
    final token = body['token']?.toString() ?? '';
    final deviceInfo = body['deviceInfo']?.toString();

    final result = await _notificationService.registerToken(
      customerId: user.id,
      token: token,
      deviceInfo: deviceInfo,
    );
    if (result['success'] != true) {
      return jsonError(result['error']?.toString() ?? 'Registration failed', statusCode: 400);
    }
    return jsonOk(result);
  }

  Future<Response> _unregister(Request request) async {
    final user = getAuthUser(request)!;
    final body = await readJsonBody(request);
    final token = body['token']?.toString() ?? '';
    await _notificationService.unregisterToken(
      customerId: user.id,
      token: token,
    );
    return jsonOk({'success': true});
  }

  Future<Response> _send(Request request) async {
    final body = await readJsonBody(request);
    final customerId = body['customerId'];
    final title = body['title']?.toString() ?? 'My Dairy';
    final message = body['body']?.toString() ?? '';

    if (customerId == null) {
      return jsonError('customerId is required', statusCode: 400);
    }

    final result = await _notificationService.sendToCustomer(
      customerId: customerId,
      title: title,
      body: message,
    );
    return jsonOk(result);
  }

  Future<Response> _broadcast(Request request) async {
    final body = await readJsonBody(request);
    final title = body['title']?.toString() ?? 'My Dairy Announcement';
    final message = body['body']?.toString() ?? '';

    final result = await _notificationService.sendBroadcast(
      title: title,
      body: message,
    );
    return jsonOk(result);
  }
}
