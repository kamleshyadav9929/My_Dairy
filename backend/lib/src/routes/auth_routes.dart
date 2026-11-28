import 'package:bcrypt/bcrypt.dart';
import 'package:dart_jsonwebtoken/dart_jsonwebtoken.dart';
import 'package:shelf/shelf.dart';
import 'package:shelf_router/shelf_router.dart';
import '../config/env.dart';
import '../middleware/auth_middleware.dart';
import '../services/supabase_service.dart';
import '../utils/json_response.dart';

class AuthRoutes {
  final SupabaseService? _supabase;
  final EnvConfig _env;

  AuthRoutes(this._supabase, this._env);

  Router get router {
    final r = Router();
    final auth = authenticateToken(_env.jwtSecret);
    final adminOnly = requireAdmin();

    r.post('/admin/login', _adminLogin);
    r.post('/customer/login', _customerLogin);
    r.post('/request-reset', _requestReset);

    r.get('/me', Pipeline().addMiddleware(auth).addHandler(_getMe));
    r.post(
      '/change-password',
      Pipeline().addMiddleware(auth).addHandler(_changePassword),
    );
    r.post(
      '/admin/reset-customer-password',
      Pipeline()
          .addMiddleware(auth)
          .addMiddleware(adminOnly)
          .addHandler(_resetCustomerPassword),
    );

    return r;
  }

  Future<Response> _adminLogin(Request request) async {
    final client = _supabase?.client;
    if (client == null) return jsonError('Database not configured', statusCode: 500);

    try {
      final body = await readJsonBody(request);
      final username = body['username']?.toString().trim() ?? '';
      final password = body['password']?.toString() ?? '';

      if (username.isEmpty || password.isEmpty) {
        return jsonError('Username and password required', statusCode: 400);
      }

      final user = await client
          .from('users')
          .select('*')
          .eq('username', username)
          .eq('role', 'admin')
          .eq('is_active', true)
          .maybeSingle();

      if (user == null) {
        return jsonError('Invalid credentials', statusCode: 401);
      }

      final hash = user['password_hash']?.toString() ?? '';
      if (hash.isEmpty || !BCrypt.checkpw(password, hash)) {
        return jsonError('Invalid credentials', statusCode: 401);
      }

      final jwt = JWT({
        'id': user['id'],
        'role': 'admin',
        'username': user['username'],
      });
      final token = jwt.sign(
        SecretKey(_env.jwtSecret),
        expiresIn: _env.jwtExpiresIn,
      );

      return jsonOk({
        'token': token,
        'user': {
          'id': user['id'],
          'username': user['username'],
          'name': user['name'],
          'role': user['role'],
        },
      });
    } catch (e) {
      return jsonError('Login failed', statusCode: 500, details: e);
    }
  }

  Future<Response> _customerLogin(Request request) async {
    final client = _supabase?.client;
    if (client == null) return jsonError('Database not configured', statusCode: 500);

    try {
      final body = await readJsonBody(request);
      final customerId = body['customerId']?.toString().trim() ?? '';
      final password = body['password']?.toString() ?? '';

      if (customerId.isEmpty || password.isEmpty) {
        return jsonError(
          'Customer ID and password are required',
          statusCode: 400,
        );
      }

      final customer = await client
          .from('customers')
          .select('*')
          .eq('amcu_customer_id', customerId)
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
        'user': {
          'id': customer['id'],
          'name': customer['name'],
          'amcuId': customer['amcu_customer_id'],
          'role': 'customer',
        },
      });
    } catch (e) {
      return jsonError('Login failed', statusCode: 500, details: e);
    }
  }

  Future<Response> _getMe(Request request) async {
    final client = _supabase?.client;
    if (client == null) return jsonError('Database not configured', statusCode: 500);
    final user = getAuthUser(request)!;

    try {
      if (user.role == 'admin') {
        final row = await client
            .from('users')
            .select('id, username, name, phone, email, role')
            .eq('id', user.id)
            .single();
        return jsonOk({'user': row});
      } else {
        final row = await client
            .from('customers')
            .select('id, amcu_customer_id, name, phone')
            .eq('id', user.id)
            .single();
        return jsonOk({
          'user': {...row, 'role': 'customer'},
        });
      }
    } catch (e) {
      return jsonError('Failed to fetch user', statusCode: 500, details: e);
    }
  }

  Future<Response> _changePassword(Request request) async {
    final client = _supabase?.client;
    if (client == null) return jsonError('Database not configured', statusCode: 500);
    final user = getAuthUser(request)!;

    try {
      final body = await readJsonBody(request);
      final currentPassword = body['currentPassword']?.toString() ?? '';
      final newPassword = body['newPassword']?.toString() ?? '';

      if (currentPassword.isEmpty || newPassword.isEmpty) {
        return jsonError('Current and new password required', statusCode: 400);
      }
      if (newPassword.length < 4) {
        return jsonError(
          'Password must be at least 4 characters',
          statusCode: 400,
        );
      }

      final table = user.role == 'admin' ? 'users' : 'customers';
      final row = await client
          .from(table)
          .select('password_hash')
          .eq('id', user.id)
          .maybeSingle();

      if (row == null) {
        return jsonError('User not found', statusCode: 404);
      }

      final hash = row['password_hash']?.toString();
      final valid = (hash != null && hash.isNotEmpty)
          ? BCrypt.checkpw(currentPassword, hash)
          : currentPassword == '1234';

      if (!valid) {
        return jsonError('Current password is incorrect', statusCode: 401);
      }

      final newHash = BCrypt.hashpw(newPassword, BCrypt.gensalt());
      await client
          .from(table)
          .update({
            'password_hash': newHash,
            'updated_at': DateTime.now().toIso8601String(),
          })
          .eq('id', user.id);

      return jsonOk({'message': 'Password changed successfully'});
    } catch (e) {
      return jsonError(
        'Failed to change password',
        statusCode: 500,
        details: e,
      );
    }
  }

  Future<Response> _requestReset(Request request) async {
    final client = _supabase?.client;
    if (client == null) return jsonError('Database not configured', statusCode: 500);

    try {
      final body = await readJsonBody(request);
      final identifier =
          (body['customerIdOrPhone'] ?? body['identifier'] ?? '').toString().trim();
      if (identifier.isEmpty) {
        return jsonError(
          'Customer ID or phone number is required',
          statusCode: 400,
        );
      }

      var customer = await client
          .from('customers')
          .select('id, name, amcu_customer_id, phone')
          .eq('amcu_customer_id', identifier)
          .maybeSingle();

      customer ??= await client
          .from('customers')
          .select('id, name, amcu_customer_id, phone')
          .eq('phone', identifier)
          .maybeSingle();

      if (customer == null) {
        return jsonOk({
          'message':
              'If an account exists with that ID/phone, a reset request has been sent to the admin.',
        });
      }

      await client.from('password_reset_requests').insert({
        'customer_id': customer['id'],
        'amcu_customer_id': customer['amcu_customer_id'],
        'customer_name': customer['name'],
        'phone': customer['phone'],
        'status': 'pending',
      });

      return jsonOk({
        'message':
            'Password reset request submitted. Please contact the dairy admin for your temporary password.',
      });
    } catch (e) {
      return jsonError(
        'Failed to submit reset request',
        statusCode: 500,
        details: e,
      );
    }
  }

  Future<Response> _resetCustomerPassword(Request request) async {
    final client = _supabase?.client;
    if (client == null) return jsonError('Database not configured', statusCode: 500);

    try {
      final body = await readJsonBody(request);
      final customerId = body['customerId'];
      final newPassword = body['newPassword']?.toString() ?? '1234';

      if (customerId == null) {
        return jsonError('Customer ID required', statusCode: 400);
      }

      final hash = BCrypt.hashpw(newPassword, BCrypt.gensalt());
      await client
          .from('customers')
          .update({
            'password_hash': hash,
            'updated_at': DateTime.now().toIso8601String(),
          })
          .eq('id', customerId);

      return jsonOk({'message': 'Customer password reset successfully'});
    } catch (e) {
      return jsonError(
        'Failed to reset customer password',
        statusCode: 500,
        details: e,
      );
    }
  }
}
