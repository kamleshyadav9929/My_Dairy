import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';
import 'package:skeletonizer/skeletonizer.dart';
import '../../core/i18n/app_strings.dart';
import '../../core/network/api_client.dart';
import '../../core/storage/local_storage.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/pdf_helper.dart';
import '../../core/widgets/dairy_widgets.dart';
import '../auth/auth_provider.dart';

class CustomerPassbookScreen extends ConsumerStatefulWidget {
  const CustomerPassbookScreen({super.key});

  @override
  ConsumerState<CustomerPassbookScreen> createState() =>
      _CustomerPassbookScreenState();
}

class _CustomerPassbookScreenState
    extends ConsumerState<CustomerPassbookScreen> {
  bool _loading = true;
  String _filter = 'all';
  List<Map<String, dynamic>> _transactions = [];
  Map<String, dynamic> _summary = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final res = await apiClient.get('/customer/me/passbook');
      final tx = List<Map<String, dynamic>>.from(
        (res['transactions'] as List? ?? []).map(
          (e) => Map<String, dynamic>.from(e as Map),
        ),
      );
      final summary = Map<String, dynamic>.from(res['summary'] as Map? ?? {});
      await LocalStorage.setCache('cust_passbook', {
        'transactions': tx,
        'summary': summary,
      });
      if (mounted) {
        setState(() {
          _transactions = tx;
          _summary = summary;
          _loading = false;
        });
      }
    } catch (_) {
      final cached = await LocalStorage.getCache('cust_passbook');
      if (mounted) {
        setState(() {
          if (cached is Map) {
            _transactions = ((cached['transactions'] as List?) ?? [])
                .map((e) => Map<String, dynamic>.from(e as Map))
                .toList();
            _summary = Map<String, dynamic>.from(
              cached['summary'] as Map? ?? {},
            );
          }
          _loading = false;
        });
      }
    }
  }

  Future<void> _exportPdf() async {
    HapticFeedback.lightImpact();
    final user = ref.read(authProvider).user ?? {};
    final bytes = await PdfHelper.buildPassbookPdf(
      customerName: user['name']?.toString() ?? 'Customer',
      amcuId: user['amcuId']?.toString() ?? '',
      transactions: _filtered,
      summary: _summary,
    );
    await PdfHelper.printOrSharePdf(bytes, 'mydairy-passbook.pdf');
  }

  Future<void> _shareSummary() async {
    HapticFeedback.lightImpact();
    final user = ref.read(authProvider).user ?? {};
    final bal = (_summary['balance'] as num?)?.toDouble() ?? 0;
    final litres = (_summary['totalLitres'] as num?)?.toDouble() ?? 0;
    final text =
        'My Dairy Passbook — ${user['name'] ?? ''}\nTotal Milk: ${litres.toStringAsFixed(2)} L\nNet Balance: ₹${bal.toStringAsFixed(2)}';
    await Share.share(text);
  }

  List<Map<String, dynamic>> get _filtered {
    if (_filter == 'all') return _transactions;
    return _transactions.where((t) => t['type'] == _filter).toList();
  }

  @override
  Widget build(BuildContext context) {
    final locale = ref.watch(localeProvider);
    final balance = (_summary['balance'] as num?)?.toDouble() ?? 0;
    final totalEarned = (_summary['totalMilkAmount'] as num?)?.toDouble() ?? 0;
    final totalPaid = (_summary['totalPaid'] as num?)?.toDouble() ?? 0;

    return Scaffold(
      appBar: AppBar(
        title: Text(AppStrings.t(locale, 'passbook')),
        actions: [
          IconButton(
            tooltip: AppStrings.t(locale, 'exportPdf'),
            onPressed: _transactions.isEmpty ? null : _exportPdf,
            icon: const Icon(LucideIcons.file_down, size: 20),
          ),
          IconButton(
            tooltip: AppStrings.t(locale, 'share'),
            onPressed: _transactions.isEmpty ? null : _shareSummary,
            icon: const Icon(LucideIcons.share_2, size: 20),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: Skeletonizer(
          enabled: _loading,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              DairyCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppStrings.t(locale, 'balance'),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '₹${balance.toStringAsFixed(2)}',
                      style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                        color: balance >= 0 ? AppColors.primary : AppColors.danger,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Earned: ₹${totalEarned.toStringAsFixed(2)}'),
                        Text('Paid: ₹${totalPaid.toStringAsFixed(2)}'),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  _FilterChip(
                    label: AppStrings.t(locale, 'all'),
                    selected: _filter == 'all',
                    onTap: () => setState(() => _filter = 'all'),
                  ),
                  const SizedBox(width: 8),
                  _FilterChip(
                    label: AppStrings.t(locale, 'milk'),
                    selected: _filter == 'milk',
                    onTap: () => setState(() => _filter = 'milk'),
                  ),
                  const SizedBox(width: 8),
                  _FilterChip(
                    label: AppStrings.t(locale, 'payments'),
                    selected: _filter == 'payment',
                    onTap: () => setState(() => _filter = 'payment'),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              if (_filtered.isEmpty && !_loading)
                EmptyStateView(
                  icon: LucideIcons.book_open,
                  title: 'No passbook entries',
                  subtitle: 'Milk collections and payments will appear here.',
                )
              else
                ..._filtered.map((t) {
                  final isMilk = t['type'] == 'milk';
                  final amt = ((isMilk ? t['credit'] : t['debit']) as num?)
                          ?.toDouble() ??
                      0;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: DairyCard(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: (isMilk ? AppColors.primary : AppColors.amber)
                                  .withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(
                              isMilk
                                  ? LucideIcons.milk
                                  : LucideIcons.banknote,
                              color: isMilk ? AppColors.primary : AppColors.amber,
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  isMilk
                                      ? '${t['quantity_litre'] ?? 0} L (${t['shift'] ?? 'M'}) • Fat ${t['fat'] ?? 0}'
                                      : 'Payment (${t['payment_mode'] ?? 'CASH'})',
                                  style: Theme.of(context).textTheme.titleMedium?.copyWith(fontSize: 14),
                                ),
                                Text(
                                  (t['date'] ?? '').toString(),
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                          Text(
                            '${isMilk ? '+' : '-'}₹${amt.toStringAsFixed(2)}',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: isMilk ? AppColors.primary : AppColors.amber,
                              fontFeatures: const [FontFeature.tabularFigures()],
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }),
            ],
          ),
        ),
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
      selectedColor: AppColors.primary.withValues(alpha: 0.16),
    );
  }
}
