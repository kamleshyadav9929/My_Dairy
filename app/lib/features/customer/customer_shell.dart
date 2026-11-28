import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/i18n/app_strings.dart';
import '../../core/network/api_client.dart';
import '../../core/network/connectivity_provider.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/dairy_widgets.dart';

final unreadCountProvider = FutureProvider.autoDispose<int>((ref) async {
  try {
    final res = await apiClient.get('/customer/me/notifications/unread-count');
    return (res['unreadCount'] as num?)?.toInt() ?? 0;
  } catch (_) {
    return 0;
  }
});

class CustomerShell extends ConsumerWidget {
  final StatefulNavigationShell navigationShell;

  const CustomerShell({super.key, required this.navigationShell});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final locale = ref.watch(localeProvider);
    final isOffline = ref.watch(isOfflineProvider).valueOrNull ?? false;
    final unread = ref.watch(unreadCountProvider).valueOrNull ?? 0;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      body: Column(
        children: [
          if (isOffline)
            SafeArea(
              bottom: false,
              child: OfflineBanner(text: AppStrings.t(locale, 'offlineBanner')),
            ),
          Expanded(child: navigationShell),
        ],
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(
              color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
            ),
          ),
        ),
        child: NavigationBar(
          selectedIndex: navigationShell.currentIndex,
          backgroundColor:
              isDark ? AppColors.darkSurface : AppColors.lightSurface,
          indicatorColor: AppColors.primary.withValues(alpha: 0.14),
          onDestinationSelected: (index) {
            HapticFeedback.selectionClick();
            navigationShell.goBranch(
              index,
              initialLocation: index == navigationShell.currentIndex,
            );
          },
          destinations: [
            NavigationDestination(
              icon: const Icon(LucideIcons.house),
              label: AppStrings.t(locale, 'home'),
            ),
            NavigationDestination(
              icon: const Icon(LucideIcons.book_open),
              label: AppStrings.t(locale, 'passbook'),
            ),
            NavigationDestination(
              icon: Badge(
                isLabelVisible: unread > 0,
                label: Text('$unread'),
                child: const Icon(LucideIcons.bell),
              ),
              label: AppStrings.t(locale, 'alerts'),
            ),
            NavigationDestination(
              icon: const Icon(LucideIcons.user),
              label: AppStrings.t(locale, 'profile'),
            ),
          ],
        ),
      ),
    );
  }
}
