import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/i18n/app_strings.dart';
import '../../core/network/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/dairy_widgets.dart';
import '../auth/auth_provider.dart';

class CustomerProfileScreen extends ConsumerStatefulWidget {
  const CustomerProfileScreen({super.key});

  @override
  ConsumerState<CustomerProfileScreen> createState() =>
      _CustomerProfileScreenState();
}

class _CustomerProfileScreenState extends ConsumerState<CustomerProfileScreen> {
  Map<String, dynamic> _profile = {};
  List<Map<String, dynamic>> _news = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final p = await apiClient.get('/customer/me/profile');
      final n = await apiClient.get('/customer/news');
      if (mounted) {
        setState(() {
          _profile = Map<String, dynamic>.from(p['customer'] as Map? ?? {});
          _news = ((n['news'] as List?) ?? [])
              .map((e) => Map<String, dynamic>.from(e as Map))
              .toList();
        });
      }
    } catch (_) {}
  }

  Future<void> _showChangePasswordDialog() async {
    final currCtrl = TextEditingController();
    final newCtrl = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Change Password'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: currCtrl,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'Current Password'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: newCtrl,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'New Password'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              try {
                await ref
                    .read(authProvider.notifier)
                    .changePassword(currCtrl.text, newCtrl.text);
                if (ctx.mounted) Navigator.pop(ctx);
                if (mounted) showAppToast(context, 'Password updated.');
              } catch (e) {
                if (mounted) showAppToast(context, e.toString(), isError: true);
              }
            },
            child: const Text('Update'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final locale = ref.watch(localeProvider);
    final themeMode = ref.watch(themeModeProvider);
    final auth = ref.watch(authProvider);

    return Scaffold(
      appBar: AppBar(title: Text(AppStrings.t(locale, 'profile'))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          DairyCard(
            child: Row(
              children: [
                CircleAvatar(
                  radius: 28,
                  backgroundColor: AppColors.primary.withValues(alpha: 0.14),
                  child: const Icon(LucideIcons.user, color: AppColors.primary, size: 26),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        (_profile['name'] ?? auth.displayName).toString(),
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      Text(
                        'AMCU ID: ${_profile['amcu_customer_id'] ?? auth.user?['amcuId'] ?? '-'}',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      if (_profile['phone'] != null)
                        Text(
                          _profile['phone'].toString(),
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          DairyCard(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(LucideIcons.languages),
                  title: Text(AppStrings.t(locale, 'language')),
                  trailing: SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(value: 'en', label: Text('EN')),
                      ButtonSegment(value: 'hi', label: Text('हिं')),
                    ],
                    selected: {locale.languageCode},
                    onSelectionChanged: (s) =>
                        ref.read(localeProvider.notifier).setLocale(s.first),
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(LucideIcons.sun_moon),
                  title: Text(AppStrings.t(locale, 'theme')),
                  trailing: DropdownButton<ThemeMode>(
                    value: themeMode,
                    underline: const SizedBox.shrink(),
                    items: const [
                      DropdownMenuItem(value: ThemeMode.system, child: Text('System')),
                      DropdownMenuItem(value: ThemeMode.light, child: Text('Light')),
                      DropdownMenuItem(value: ThemeMode.dark, child: Text('Dark')),
                    ],
                    onChanged: (mode) {
                      if (mode != null) {
                        ref.read(themeModeProvider.notifier).setTheme(mode);
                      }
                    },
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(LucideIcons.key_round),
                  title: const Text('Change Password'),
                  trailing: const Icon(LucideIcons.chevron_right, size: 18),
                  onTap: _showChangePasswordDialog,
                ),
              ],
            ),
          ),
          if (_news.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text(AppStrings.t(locale, 'news'), style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            ..._news.map(
              (item) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: DairyCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text((item['title'] ?? '').toString(), style: Theme.of(context).textTheme.titleMedium?.copyWith(fontSize: 14)),
                      const SizedBox(height: 4),
                      Text((item['content'] ?? '').toString(), style: Theme.of(context).textTheme.bodySmall),
                    ],
                  ),
                ),
              ),
            ),
          ],
          const SizedBox(height: 20),
          OutlinedButton.icon(
            onPressed: () => ref.read(authProvider.notifier).logout(),
            icon: const Icon(LucideIcons.log_out, color: AppColors.danger),
            label: Text(
              AppStrings.t(locale, 'logout'),
              style: const TextStyle(color: AppColors.danger),
            ),
          ),
        ],
      ),
    );
  }
}
