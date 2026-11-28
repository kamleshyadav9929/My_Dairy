import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/network/api_client.dart';
import '../../core/storage/local_storage.dart';

class AuthState {
  final bool isLoading;
  final Map<String, dynamic>? user;
  final String? token;

  const AuthState({
    this.isLoading = true,
    this.user,
    this.token,
  });

  bool get isAuthenticated => user != null && token != null;
  String get role => user?['role']?.toString() ?? 'customer';
  bool get isAdmin => role == 'admin';
  String get displayName => user?['name']?.toString() ?? 'User';
}

final authProvider = NotifierProvider<AuthNotifier, AuthState>(AuthNotifier.new);

class AuthNotifier extends Notifier<AuthState> {
  @override
  AuthState build() {
    _restore();
    return const AuthState(isLoading: true);
  }

  Future<void> _restore() async {
    final token = await LocalStorage.getToken();
    final user = await LocalStorage.getUser();
    if (token != null && token.isNotEmpty && user != null) {
      state = AuthState(isLoading: false, token: token, user: user);
    } else {
      state = const AuthState(isLoading: false);
    }
  }

  Future<void> loginCustomer(String identifier, String password) async {
    final res = await apiClient.post(
      '/customer/auth/login',
      body: {'customerIdOrPhone': identifier, 'password': password},
      withAuth: false,
    );
    final token = res['token']?.toString() ?? '';
    final customer = Map<String, dynamic>.from(res['customer'] as Map);
    customer['role'] = 'customer';

    await LocalStorage.saveAuth(token, customer);
    state = AuthState(isLoading: false, token: token, user: customer);
  }

  Future<void> loginAdmin(String username, String password) async {
    final res = await apiClient.post(
      '/auth/admin/login',
      body: {'username': username, 'password': password},
      withAuth: false,
    );
    final token = res['token']?.toString() ?? '';
    final user = Map<String, dynamic>.from(res['user'] as Map);
    user['role'] = 'admin';

    await LocalStorage.saveAuth(token, user);
    state = AuthState(isLoading: false, token: token, user: user);
  }

  Future<String> requestPasswordReset(String identifier) async {
    final res = await apiClient.post(
      '/auth/request-reset',
      body: {'customerIdOrPhone': identifier},
      withAuth: false,
    );
    return res['message']?.toString() ?? 'Reset request submitted.';
  }

  Future<void> changePassword(String currentPassword, String newPassword) async {
    await apiClient.post(
      '/auth/change-password',
      body: {'currentPassword': currentPassword, 'newPassword': newPassword},
    );
  }

  Future<void> logout() async {
    await LocalStorage.clearAuth();
    state = const AuthState(isLoading: false);
  }
}
