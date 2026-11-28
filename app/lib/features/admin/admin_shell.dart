import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_theme.dart';
import '../auth/auth_provider.dart';

class AdminShell extends ConsumerStatefulWidget {
  final Widget child;
  final String location;

  const AdminShell({
    super.key,
    required this.child,
    required this.location,
  });

  @override
  ConsumerState<AdminShell> createState() => _AdminShellState();
}

class _AdminShellState extends ConsumerState<AdminShell> {
  bool _collapsed = false;

  static const _items = [
    ('/admin', 'Dashboard', LucideIcons.layout_dashboard),
    ('/admin/customers', 'Customers', LucideIcons.users),
    ('/admin/entries', 'Milk Entries', LucideIcons.milk),
    ('/admin/payments', 'Payments', LucideIcons.indian_rupee),
    ('/admin/amcu', 'AMCU Live', LucideIcons.cpu),
    ('/admin/reports', 'Reports', LucideIcons.file_text),
    ('/admin/settings', 'Settings', LucideIcons.settings),
  ];

  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.of(context).size.width >= 900;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final bgColor = isDark ? AppColors.darkSurface : AppColors.lightSurface;

    Widget navList({required bool compact, VoidCallback? onNavigate}) {
      return Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: AppColors.primary,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(LucideIcons.milk, color: Colors.white, size: 20),
                ),
                if (!compact) ...[
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      'My Dairy Admin',
                      style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
              children: _items.map((item) {
                final selected = widget.location == item.$1;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: ListTile(
                    selected: selected,
                    selectedTileColor: AppColors.primary.withValues(alpha: 0.12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    leading: Icon(
                      item.$3,
                      size: 20,
                      color: selected ? AppColors.primary : null,
                    ),
                    title: compact
                        ? null
                        : Text(
                            item.$2,
                            style: TextStyle(
                              fontWeight:
                                  selected ? FontWeight.w600 : FontWeight.w500,
                              color: selected ? AppColors.primary : null,
                            ),
                          ),
                    onTap: () {
                      context.go(item.$1);
                      onNavigate?.call();
                    },
                  ),
                );
              }).toList(),
            ),
          ),
          const Divider(height: 1),
          ListTile(
            leading: const Icon(LucideIcons.log_out, color: AppColors.danger, size: 20),
            title: compact
                ? null
                : const Text('Sign Out', style: TextStyle(color: AppColors.danger)),
            onTap: () => ref.read(authProvider.notifier).logout(),
          ),
        ],
      );
    }

    if (isWide) {
      return Scaffold(
        body: Row(
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: _collapsed ? 76 : 248,
              decoration: BoxDecoration(
                color: bgColor,
                border: Border(right: BorderSide(color: borderColor)),
              ),
              child: SafeArea(
                child: Column(
                  children: [
                    Expanded(child: navList(compact: _collapsed)),
                    IconButton(
                      tooltip: _collapsed ? 'Expand' : 'Collapse',
                      onPressed: () => setState(() => _collapsed = !_collapsed),
                      icon: Icon(
                        _collapsed
                            ? LucideIcons.panel_left_open
                            : LucideIcons.panel_left_close,
                        size: 18,
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                ),
              ),
            ),
            Expanded(child: widget.child),
          ],
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('My Dairy Admin'),
        actions: [
          IconButton(
            tooltip: 'Sign Out',
            onPressed: () => ref.read(authProvider.notifier).logout(),
            icon: const Icon(LucideIcons.log_out, size: 20),
          ),
        ],
      ),
      drawer: Drawer(
        child: SafeArea(
          child: Builder(
            builder: (ctx) => navList(
              compact: false,
              onNavigate: () => Navigator.pop(ctx),
            ),
          ),
        ),
      ),
      body: widget.child,
    );
  }
}
