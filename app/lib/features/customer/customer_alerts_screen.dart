import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:skeletonizer/skeletonizer.dart';
import '../../core/i18n/app_strings.dart';
import '../../core/network/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/dairy_widgets.dart';
import 'customer_shell.dart';

class CustomerAlertsScreen extends ConsumerStatefulWidget {
  const CustomerAlertsScreen({super.key});

  @override
  ConsumerState<CustomerAlertsScreen> createState() =>
      _CustomerAlertsScreenState();
}

class _CustomerAlertsScreenState extends ConsumerState<CustomerAlertsScreen> {
  bool _loading = true;
  List<Map<String, dynamic>> _items = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final res = await apiClient.get('/customer/me/notifications');
      final list = List<Map<String, dynamic>>.from(
        (res['notifications'] as List? ?? []).map(
          (e) => Map<String, dynamic>.from(e as Map),
        ),
      );
      if (mounted) {
        setState(() {
          _items = list;
          _loading = false;
        });
      }
      ref.invalidate(unreadCountProvider);
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _markAllRead() async {
    await apiClient.put('/customer/me/notifications/read-all');
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final locale = ref.watch(localeProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(AppStrings.t(locale, 'alerts')),
        actions: [
          TextButton(
            onPressed: _items.isEmpty ? null : _markAllRead,
            child: const Text('Mark all read'),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: Skeletonizer(
          enabled: _loading,
          child: _items.isEmpty && !_loading
              ? EmptyStateView(
                  icon: LucideIcons.bell_off,
                  title: 'No notifications yet',
                  subtitle: 'Collection receipts and payment alerts will appear here.',
                )
              : ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: _items.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final n = _items[index];
                    final isRead = n['is_read'] == true;
                    return DairyCard(
                      onTap: () async {
                        if (!isRead) {
                          await apiClient.put(
                            '/customer/me/notifications/${n['id']}/read',
                          );
                          await _load();
                        }
                      },
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: (isRead ? Colors.grey : AppColors.primary)
                                  .withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(
                              LucideIcons.bell,
                              size: 18,
                              color: isRead ? Colors.grey : AppColors.primary,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  (n['title'] ?? 'Alert').toString(),
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleMedium
                                      ?.copyWith(fontSize: 14),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  (n['message'] ?? '').toString(),
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                          if (!isRead)
                            Container(
                              width: 8,
                              height: 8,
                              margin: const EdgeInsets.only(top: 6),
                              decoration: const BoxDecoration(
                                color: AppColors.primary,
                                shape: BoxShape.circle,
                              ),
                            ),
                        ],
                      ),
                    );
                  },
                ),
        ),
      ),
    );
  }
}
