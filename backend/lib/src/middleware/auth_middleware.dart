import 'package:dart_jsonwebtoken/dart_jsonwebtoken.dart';
import 'package:shelf/shelf.dart';
import '../utils/json_response.dart';

class AuthUser {
  final dynamic id;
  final String role;
  final String? username;
  final String? name;

  const AuthUser({
    required this.id,
    required this.role,
    this.username,
    this.name,
  });

  factory AuthUser.fromMap(Map<String, dynamic> map) {
    return AuthUser(
      id: map['id'],
      role: map['role']?.toString() ?? '',
      username: map['username']?.toString(),
      name: map['name']?.toString(),
    );
  }
}

const _authUserContextKey = 'auth_user';

AuthUser? getAuthUser(Request request) {
  final value = request.context[_authUserContextKey];
  return value is AuthUser ? value : null;
}

Middleware authenticateToken(String jwtSecret) {
  return (Handler innerHandler) {
    return (Request request) async {
      final authHeader = request.headers['authorization'];
      if (authHeader == null || !authHeader.startsWith('Bearer ')) {
        return jsonError('Access token required', statusCode: 401);
      }
      final token = authHeader.substring(7).trim();
      if (token.isEmpty) {
        return jsonError('Access token required', statusCode: 401);
      }

      try {
        final jwt = JWT.verify(token, SecretKey(jwtSecret));
        final payload = jwt.payload;
        if (payload is! Map) {
          return jsonError('Invalid token payload', statusCode: 403);
        }
        final user = AuthUser.fromMap(Map<String, dynamic>.from(payload));
        final updated = request.change(context: {_authUserContextKey: user});
        return await innerHandler(updated);
      } on JWTExpiredException {
        return jsonError('Token expired', statusCode: 401);
      } on JWTException {
        return jsonError('Invalid token', statusCode: 403);
      }
    };
  };
}

Middleware requireAdmin() {
  return (Handler innerHandler) {
    return (Request request) async {
      final user = getAuthUser(request);
      if (user == null || user.role != 'admin') {
        return jsonError('Admin access required', statusCode: 403);
      }
      return await innerHandler(request);
    };
  };
}

Middleware authenticateCustomer() {
  return (Handler innerHandler) {
    return (Request request) async {
      final user = getAuthUser(request);
      if (user == null || user.role != 'customer') {
        return jsonError('Customer access required', statusCode: 403);
      }
      return await innerHandler(request);
    };
  };
}

bool canAccessCustomerData(AuthUser user, String requestedCustomerId) {
  if (user.role == 'admin') return true;
  return user.id.toString() == requestedCustomerId;
}
