import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:skeletonizer/skeletonizer.dart';
import '../../core/i18n/app_strings.dart';
import '../../core/network/api_client.dart';
import '../../core/storage/local_storage.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/dairy_widgets.dart';
import '../auth/auth_provider.dart';

class CustomerDashboardScreen extends ConsumerStatefulWidget {
  const CustomerDashboardScreen({super.key});

  @override
  ConsumerState<CustomerDashboardScreen> createState() =>
      _CustomerDashboardScreenState();
}

class _CustomerDashboardScreenState
    extends ConsumerState<CustomerDashboardScreen> {
  bool _loading = true;
  Map<String, dynamic> _summary = {};
  Map<String, dynamic> _today = {};
  List<Map<String, dynamic>> _trends = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final results = await Future.wait([
        apiClient.get('/customer/me/summary'),
        apiClient.get('/customer/me/today-collection'),
        apiClient.get('/customer/me/collection-trends', query: {'days': '7'}),
      ]);

      final summary = results[0];
      final today = results[1];
      final entries = List<Map<String, dynamic>>.from(
        (results[2]['entries'] as List? ?? []).map(
          (e) => Map<String, dynamic>.from(e as Map),
        ),
      );

      await LocalStorage.setCache('cust_summary', summary);
      await LocalStorage.setCache('cust_today', today);
      await LocalStorage.setCache('cust_trends', entries);

      // Save recent entries as thermal slips
      if (entries.isNotEmpty) {
        await LocalStorage.saveSlips(entries.take(20).toList());
      }

      if (mounted) {
        setState(() {
          _summary = summary;
          _today = today;
          _trends = entries;
          _loading = false;
        });
      }
    } catch (_) {
      final cachedSummary = await LocalStorage.getCache('cust_summary');
      final cachedToday = await LocalStorage.getCache('cust_today');
      final cachedTrends = await LocalStorage.getCache('cust_trends');
      if (mounted) {
        setState(() {
          if (cachedSummary is Map) {
            _summary = Map<String, dynamic>.from(cachedSummary);
          }
          if (cachedToday is Map) {
            _today = Map<String, dynamic>.from(cachedToday);
          }
          if (cachedTrends is List) {
            _trends = cachedTrends
                .map((e) => Map<String, dynamic>.from(e as Map))
                .toList();
          }
          _loading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final locale = ref.watch(localeProvider);
    final auth = ref.watch(authProvider);
    final morning = (_today['morning'] as Map?) ?? {};
    final evening = (_today['evening'] as Map?) ?? {};
    final total = (_today['total'] as Map?) ?? {};

    final totalLitres = (_summary['totalMilkQty'] as num?)?.toDouble() ?? 0;
    final totalEarnings = (_summary['totalAmount'] as num?)?.toDouble() ?? 0;
    final pouringDays = (_summary['pouringDays'] as num?)?.toInt() ?? 0;
    final avgFat = (_summary['avgFat'] as num?)?.toDouble() ?? 0;
    final avgSnf = (_summary['avgSnf'] as num?)?.toDouble() ?? 0;

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(auth.displayName),
            Text(
              'ID: ${auth.user?['amcuId'] ?? auth.user?['amcu_customer_id'] ?? '-'}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: AppStrings.t(locale, 'slips'),
            onPressed: () => context.push('/customer/slips'),
            icon: const Icon(LucideIcons.receipt_text),
          ),
          IconButton(
            tooltip: 'Refresh',
            onPressed: _load,
            icon: const Icon(LucideIcons.refresh_cw, size: 20),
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
              // Today's collection hero card
              DairyCard(
                color: AppColors.primary,
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          AppStrings.t(locale, 'todayCollection'),
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const Icon(LucideIcons.milk, color: Colors.white, size: 20),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Text(
                          '${((total['qty'] as num?)?.toDouble() ?? 0).toStringAsFixed(2)} L',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 28,
                            fontWeight: FontWeight.w700,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Text(
                          '₹${((total['amount'] as num?)?.toDouble() ?? 0).toStringAsFixed(2)}',
                          style: const TextStyle(
                            color: Color(0xFFBBF7D0),
                            fontSize: 18,
                            fontWeight: FontWeight.w600,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: _ShiftPill(
                            label: AppStrings.t(locale, 'morning'),
                            qty: (morning['qty'] as num?)?.toDouble() ?? 0,
                            fat: (morning['fat'] as num?)?.toDouble() ?? 0,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _ShiftPill(
                            label: AppStrings.t(locale, 'evening'),
                            qty: (evening['qty'] as num?)?.toDouble() ?? 0,
                            fat: (evening['fat'] as num?)?.toDouble() ?? 0,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ).animate().fadeIn(duration: 240.ms),
              const SizedBox(height: 16),

              // Monthly metrics grid
              GridView.count(
                crossAxisCount: MediaQuery.of(context).size.width > 600 ? 4 : 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 1.45,
                children: [
                  MetricTile(
                    label: AppStrings.t(locale, 'monthlyMilk'),
                    value: '${totalLitres.toStringAsFixed(1)} L',
                    icon: LucideIcons.droplets,
                    accent: AppColors.primary,
                  ),
                  MetricTile(
                    label: AppStrings.t(locale, 'monthlyEarnings'),
                    value: '₹${totalEarnings.toStringAsFixed(0)}',
                    icon: LucideIcons.indian_rupee,
                    accent: AppColors.amber,
                  ),
                  MetricTile(
                    label: AppStrings.t(locale, 'pouringDays'),
                    value: '$pouringDays',
                    icon: LucideIcons.calendar_days,
                    accent: AppColors.info,
                  ),
                  MetricTile(
                    label: '${AppStrings.t(locale, 'fat')} / ${AppStrings.t(locale, 'snf')}',
                    value: '${avgFat.toStringAsFixed(1)} / ${avgSnf.toStringAsFixed(1)}',
                    icon: LucideIcons.flask_conical,
                    accent: AppColors.primaryLight,
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // 7-day trend chart
              DairyCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          '7-Day Collection Trend',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        TextButton.icon(
                          onPressed: () => context.push('/customer/slips'),
                          icon: const Icon(LucideIcons.receipt_text, size: 16),
                          label: Text(AppStrings.t(locale, 'slips')),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      height: 170,
                      child: _trends.isEmpty
                          ? const Center(child: Text('No recent entries'))
                          : LineChart(
                              LineChartData(
                                gridData: const FlGridData(show: false),
                                titlesData: const FlTitlesData(
                                  leftTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                                  rightTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                                  topTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                                  bottomTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                                ),
                                borderData: FlBorderData(show: false),
                                lineBarsData: [
                                  LineChartBarData(
                                    spots: _trends.reversed
                                        .toList()
                                        .asMap()
                                        .entries
                                        .map(
                                          (e) => FlSpot(
                                            e.key.toDouble(),
                                            (e.value['quantity_litre'] as num?)?.toDouble() ?? 0,
                                          ),
                                        )
                                        .toList(),
                                    isCurved: true,
                                    color: AppColors.primary,
                                    barWidth: 3,
                                    dotData: const FlDotData(show: true),
                                    belowBarData: BarAreaData(
                                      show: true,
                                      color: AppColors.primary.withValues(alpha: 0.14),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ShiftPill extends StatelessWidget {
  final String label;
  final double qty;
  final double fat;

  const _ShiftPill({
    required this.label,
    required this.qty,
    required this.fat,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(color: Colors.white70, fontSize: 12),
          ),
          const SizedBox(height: 2),
          Text(
            '${qty.toStringAsFixed(1)} L • Fat ${fat.toStringAsFixed(1)}',
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w600,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }
}
