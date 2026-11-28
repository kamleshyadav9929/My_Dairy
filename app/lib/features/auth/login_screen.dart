import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/i18n/app_strings.dart';
import '../../core/network/api_client.dart';
import '../../core/storage/local_storage.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/dairy_widgets.dart';
import 'auth_provider.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  bool _isAdmin = false;
  bool _obscurePassword = true;
  bool _submitting = false;
  final _idCtrl = TextEditingController();
  final _passCtrl = TextEditingController();

  @override
  void dispose() {
    _idCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final id = _idCtrl.text.trim();
    final pass = _passCtrl.text;
    if (id.isEmpty || pass.isEmpty) {
      showAppToast(context, 'Please enter your ID and password.', isError: true);
      return;
    }

    HapticFeedback.lightImpact();
    setState(() => _submitting = true);
    try {
      final notifier = ref.read(authProvider.notifier);
      if (_isAdmin) {
        await notifier.loginAdmin(id, pass);
      } else {
        await notifier.loginCustomer(id, pass);
      }
    } catch (e) {
      if (mounted) {
        showAppToast(context, e.toString(), isError: true);
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _showForgotPasswordSheet() async {
    final ctrl = TextEditingController(text: _idCtrl.text.trim());
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(
          left: 24,
          right: 24,
          top: 24,
          bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Request Password Reset', style: Theme.of(ctx).textTheme.titleLarge),
            const SizedBox(height: 6),
            Text(
              'Enter your AMCU ID or phone number to notify the dairy admin.',
              style: Theme.of(ctx).textTheme.bodySmall,
            ),
            const SizedBox(height: 16),
            TextField(
              controller: ctrl,
              decoration: const InputDecoration(
                labelText: 'AMCU ID or Phone',
                prefixIcon: Icon(LucideIcons.user, size: 18),
              ),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: () async {
                final val = ctrl.text.trim();
                if (val.isEmpty) return;
                Navigator.pop(ctx);
                try {
                  final msg = await ref
                      .read(authProvider.notifier)
                      .requestPasswordReset(val);
                  if (mounted) showAppToast(context, msg);
                } catch (e) {
                  if (mounted) showAppToast(context, e.toString(), isError: true);
                }
              },
              child: const Text('Send Reset Request'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showServerConfigDialog() async {
    final current = await apiClient.getBaseUrl();
    if (!mounted) return;
    final ctrl = TextEditingController(text: current);
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Backend Server URL'),
        content: TextField(
          controller: ctrl,
          decoration: InputDecoration(
            hintText: ApiClient.defaultBaseUrl,
            labelText: 'API Base URL',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () async {
              await LocalStorage.setApiUrl('');
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('Reset Default'),
          ),
          ElevatedButton(
            onPressed: () async {
              await LocalStorage.setApiUrl(ctrl.text);
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final locale = ref.watch(localeProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Row(
                          children: [
                            Container(
                              width: 48,
                              height: 48,
                              decoration: BoxDecoration(
                                color: AppColors.primary,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: const Icon(
                                LucideIcons.milk,
                                color: Colors.white,
                                size: 24,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    AppStrings.t(locale, 'appName'),
                                    style: Theme.of(context).textTheme.titleLarge,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  Text(
                                    AppStrings.t(locale, 'tagline'),
                                    style: Theme.of(context).textTheme.bodySmall,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      Row(
                        children: [
                          IconButton(
                            tooltip: 'Language',
                            onPressed: () {
                              final next = locale.languageCode == 'en' ? 'hi' : 'en';
                              ref.read(localeProvider.notifier).setLocale(next);
                            },
                            icon: const Icon(LucideIcons.languages, size: 20),
                          ),
                          IconButton(
                            tooltip: 'Server URL',
                            onPressed: _showServerConfigDialog,
                            icon: const Icon(LucideIcons.server, size: 20),
                          ),
                        ],
                      ),
                    ],
                  ).animate().fadeIn(duration: 240.ms),
                  const SizedBox(height: 28),
                  DairyCard(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            color: isDark
                                ? AppColors.darkSurfaceAlt
                                : AppColors.lightCanvas,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: isDark
                                  ? AppColors.darkBorder
                                  : AppColors.lightBorder,
                            ),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: _RoleTab(
                                  label: AppStrings.t(locale, 'customerLogin'),
                                  icon: LucideIcons.user,
                                  selected: !_isAdmin,
                                  onTap: () {
                                    HapticFeedback.selectionClick();
                                    setState(() => _isAdmin = false);
                                  },
                                ),
                              ),
                              Expanded(
                                child: _RoleTab(
                                  label: AppStrings.t(locale, 'adminLogin'),
                                  icon: LucideIcons.shield_check,
                                  selected: _isAdmin,
                                  onTap: () {
                                    HapticFeedback.selectionClick();
                                    setState(() => _isAdmin = true);
                                  },
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 24),
                        TextField(
                          controller: _idCtrl,
                          textInputAction: TextInputAction.next,
                          decoration: InputDecoration(
                            labelText: _isAdmin
                                ? AppStrings.t(locale, 'username')
                                : AppStrings.t(locale, 'amcuIdOrPhone'),
                            prefixIcon: Icon(
                              _isAdmin ? LucideIcons.shield : LucideIcons.hash,
                              size: 18,
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        TextField(
                          controller: _passCtrl,
                          obscureText: _obscurePassword,
                          onSubmitted: (_) => _submit(),
                          decoration: InputDecoration(
                            labelText: AppStrings.t(locale, 'password'),
                            prefixIcon: const Icon(LucideIcons.lock, size: 18),
                            suffixIcon: IconButton(
                              onPressed: () => setState(
                                () => _obscurePassword = !_obscurePassword,
                              ),
                              icon: Icon(
                                _obscurePassword
                                    ? LucideIcons.eye
                                    : LucideIcons.eye_off,
                                size: 18,
                              ),
                            ),
                          ),
                        ),
                        if (!_isAdmin) ...[
                          const SizedBox(height: 8),
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton(
                              onPressed: _showForgotPasswordSheet,
                              child: Text(AppStrings.t(locale, 'forgotPassword')),
                            ),
                          ),
                        ] else
                          const SizedBox(height: 20),
                        ElevatedButton.icon(
                          onPressed: _submitting ? null : _submit,
                          icon: _submitting
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(LucideIcons.log_in, size: 18),
                          label: Text(AppStrings.t(locale, 'signIn')),
                        ),
                      ],
                    ),
                  ).animate().fadeIn(duration: 280.ms).slideY(begin: 0.04, end: 0),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RoleTab extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _RoleTab({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        height: 44,
        decoration: BoxDecoration(
          color: selected ? AppColors.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 16,
              color: selected
                  ? Colors.white
                  : Theme.of(context).textTheme.bodySmall?.color,
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: selected
                      ? Colors.white
                      : Theme.of(context).textTheme.bodySmall?.color,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
