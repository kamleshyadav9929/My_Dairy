import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/i18n/app_strings.dart';
import '../../core/storage/local_storage.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/pdf_helper.dart';
import '../../core/widgets/dairy_widgets.dart';
import '../auth/auth_provider.dart';

class SlipManagerScreen extends ConsumerStatefulWidget {
  const SlipManagerScreen({super.key});

  @override
  ConsumerState<SlipManagerScreen> createState() => _SlipManagerScreenState();
}

class _SlipManagerScreenState extends ConsumerState<SlipManagerScreen> {
  List<Map<String, dynamic>> _slips = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final slips = await LocalStorage.getSlips();
    if (mounted) setState(() => _slips = slips);
  }

  @override
  Widget build(BuildContext context) {
    final locale = ref.watch(localeProvider);
    final user = ref.watch(authProvider).user ?? {};

    return Scaffold(
      appBar: AppBar(title: Text(AppStrings.t(locale, 'slips'))),
      body: _slips.isEmpty
          ? EmptyStateView(
              icon: LucideIcons.receipt_text,
              title: 'No milk slips saved yet',
              subtitle: 'Open your Home dashboard while online to sync recent milk slips.',
            )
          : PageView.builder(
              controller: PageController(viewportFraction: 0.88),
              itemCount: _slips.length,
              itemBuilder: (context, index) {
                final slip = _slips[index];
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 24),
                  child: DairyCard(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              AppStrings.t(locale, 'appName'),
                              style: Theme.of(context).textTheme.titleLarge,
                            ),
                            StatusBadge(
                              label: (slip['shift'] == 'E')
                                  ? AppStrings.t(locale, 'evening')
                                  : AppStrings.t(locale, 'morning'),
                              color: AppColors.primary,
                            ),
                          ],
                        ),
                        const Divider(height: 28),
                        _SlipRow('Date', (slip['date'] ?? '-').toString()),
                        _SlipRow('Farmer', (user['name'] ?? '-').toString()),
                        _SlipRow('Milk Type', (slip['milk_type'] ?? 'COW').toString()),
                        _SlipRow('Quantity', '${slip['quantity_litre'] ?? 0} L'),
                        _SlipRow('Fat / SNF', '${slip['fat'] ?? 0}% / ${slip['snf'] ?? 0}%'),
                        _SlipRow('Rate', '₹${slip['rate_per_litre'] ?? 0}/L'),
                        const Divider(height: 28),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              AppStrings.t(locale, 'amount'),
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            Text(
                              '₹${slip['amount'] ?? 0}',
                              style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                                color: AppColors.primary,
                              ),
                            ),
                          ],
                        ),
                        const Spacer(),
                        OutlinedButton.icon(
                          onPressed: () async {
                            final bytes = await PdfHelper.buildPassbookPdf(
                              customerName: user['name']?.toString() ?? 'Farmer',
                              amcuId: user['amcuId']?.toString() ?? '',
                              transactions: [
                                {...slip, 'type': 'milk', 'credit': slip['amount'], 'debit': 0},
                              ],
                              summary: {'balance': slip['amount'] ?? 0},
                            );
                            await PdfHelper.printOrSharePdf(bytes, 'milk-slip-${slip['date'] ?? 'today'}.pdf');
                          },
                          icon: const Icon(LucideIcons.printer, size: 18),
                          label: const Text('Save / Print Slip PDF'),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }
}

class _SlipRow extends StatelessWidget {
  final String label;
  final String value;
  const _SlipRow(this.label, this.value);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: Theme.of(context).textTheme.bodySmall),
          Text(value, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontSize: 15)),
        ],
      ),
    );
  }
}
