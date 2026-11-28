import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../features/admin/admin_amcu_screen.dart';
import '../../features/admin/admin_customers_screen.dart';
import '../../features/admin/admin_dashboard_screen.dart';
import '../../features/admin/admin_entries_screen.dart';
import '../../features/admin/admin_payments_screen.dart';
import '../../features/admin/admin_reports_settings_screen.dart';
import '../../features/admin/admin_shell.dart';
import '../../features/auth/auth_provider.dart';
import '../../features/auth/login_screen.dart';
import '../../features/customer/customer_alerts_screen.dart';
import '../../features/customer/customer_dashboard_screen.dart';
import '../../features/customer/customer_passbook_screen.dart';
import '../../features/customer/customer_profile_screen.dart';
import '../../features/customer/customer_shell.dart';
import '../../features/customer/slip_manager_screen.dart';

final appRouterProvider = Provider<GoRouter>((ref) {
  final auth = ref.watch(authProvider);

  return GoRouter(
    initialLocation: '/login',
    redirect: (context, state) {
      if (auth.isLoading) return null;
      final loc = state.matchedLocation;

      if (!auth.isAuthenticated) {
        return loc == '/login' ? null : '/login';
      }

      if (loc == '/login' || loc == '/') {
        return auth.isAdmin ? '/admin' : '/customer/dashboard';
      }

      if (auth.isAdmin && loc.startsWith('/customer')) {
        return '/admin';
      }
      if (!auth.isAdmin && loc.startsWith('/admin')) {
        return '/customer/dashboard';
      }
      return null;
    },
    routes: [
      GoRoute(
        path: '/login',
        builder: (context, state) => const LoginScreen(),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => CustomerShell(navigationShell: shell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/customer/dashboard',
                builder: (context, state) => const CustomerDashboardScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/customer/passbook',
                builder: (context, state) => const CustomerPassbookScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/customer/alerts',
                builder: (context, state) => const CustomerAlertsScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/customer/profile',
                builder: (context, state) => const CustomerProfileScreen(),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: '/customer/slips',
        builder: (context, state) => const SlipManagerScreen(),
      ),
      ShellRoute(
        builder: (context, state, child) =>
            AdminShell(location: state.matchedLocation, child: child),
        routes: [
          GoRoute(
            path: '/admin',
            builder: (context, state) => const AdminDashboardScreen(),
          ),
          GoRoute(
            path: '/admin/customers',
            builder: (context, state) => const AdminCustomersScreen(),
          ),
          GoRoute(
            path: '/admin/entries',
            builder: (context, state) => const AdminEntriesScreen(),
          ),
          GoRoute(
            path: '/admin/payments',
            builder: (context, state) => const AdminPaymentsScreen(),
          ),
          GoRoute(
            path: '/admin/amcu',
            builder: (context, state) => const AdminAmcuScreen(),
          ),
          GoRoute(
            path: '/admin/reports',
            builder: (context, state) => const AdminReportsScreen(),
          ),
          GoRoute(
            path: '/admin/settings',
            builder: (context, state) => const AdminSettingsScreen(),
          ),
        ],
      ),
    ],
  );
});
