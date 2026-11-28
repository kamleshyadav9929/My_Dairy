import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:go_router/go_router.dart';
import 'package:skeletonizer/skeletonizer.dart';
import '../../core/network/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/dairy_widgets.dart';

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  bool _loading = true;
  Map<String, dynamic> _today = {};
  List<Map<String, dynamic>> _entries = [];
  int _customerCount = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final results = await Future.wait([
        apiClient.get('/entries/today'),
        apiClient.get('/entries', query: {'limit': '25'}),
        apiClient.get('/customers'),
      ]);
      if (mounted) {
        setState(() {
          _today = results[0];
          _entries = ((results[1]['entries'] as List?) ?? [])
              .map((e) => Map<String, dynamic>.from(e as Map))
              .toList();
          _customerCount = ((results[2]['customers'] as List?) ?? []).length;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final totalLitres = (_today['totalLitres'] as num?)?.toDouble() ?? 0;
    final totalAmt = (_today['totalAmount'] as num?)?.toDouble() ?? 0;
    final avgFat = (_today['avgFat'] as num?)?.toDouble() ?? 0;

    return RefreshIndicator(
      onRefresh: _load,
      child: Skeletonizer(
        enabled: _loading,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Dairy Overview',
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                ElevatedButton.icon(
                  onPressed: () => context.go('/admin/entries'),
                  icon: const Icon(LucideIcons.plus, size: 18),
                  label: const Text('New Entry'),
                ),
              ],
            ),
            const SizedBox(height: 16),
            GridView.count(
              crossAxisCount: MediaQuery.of(context).size.width > 900 ? 4 : 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 1.5,
              children: [
                MetricTile(
                  label: "Today's Milk",
                  value: '${totalLitres.toStringAsFixed(1)} L',
                  icon: LucideIcons.milk,
                  accent: AppColors.primary,
                ),
                MetricTile(
                  label: "Today's Value",
                  value: '₹${totalAmt.toStringAsFixed(0)}',
                  icon: LucideIcons.indian_rupee,
                  accent: AppColors.amber,
                ),
                MetricTile(
                  label: 'Avg Fat',
                  value: '${avgFat.toStringAsFixed(1)}%',
                  icon: LucideIcons.flask_conical,
                  accent: AppColors.info,
                ),
                MetricTile(
                  label: 'Customers',
                  value: '$_customerCount',
                  icon: LucideIcons.users,
                  accent: AppColors.primaryLight,
                ),
              ],
            ),
            const SizedBox(height: 16),
            DairyCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Recent Collection Volume',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 180,
                    child: _entries.isEmpty
                        ? const Center(child: Text('No entries recorded yet'))
                        : BarChart(
                            BarChartData(
                              gridData: const FlGridData(show: false),
                              titlesData: const FlTitlesData(show: false),
                              borderData: FlBorderData(show: false),
                              barGroups: _entries
                                  .take(12)
                                  .toList()
                                  .reversed
                                  .toList()
                                  .asMap()
                                  .entries
                                  .map(
                                    (e) => BarChartGroupData(
                                      x: e.key,
                                      barRods: [
                                        BarChartRodData(
                                          toY: (e.value['quantity_litre'] as num?)
                                                  ?.toDouble() ??
                                              0,
                                          color: AppColors.primary,
                                          width: 14,
                                          borderRadius:
                                              BorderRadius.circular(6),
                                        ),
                                      ],
                                    ),
                                  )
                                  .toList(),
                            ),
                          ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Recent Milk Entries',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 10),
            ..._entries.take(8).map((e) {
              final cust = (e['customers'] as Map?) ?? {};
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: DairyCard(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${cust['name'] ?? 'Customer'} (#${cust['amcu_customer_id'] ?? '-'})',
                              style: Theme.of(context)
                                  .textTheme
                                  .titleMedium
                                  ?.copyWith(fontSize: 14),
                            ),
                            Text(
                              '${e['date']} • ${e['shift']} • ${e['milk_type']} • Fat ${e['fat']} / SNF ${e['snf']}',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            '${e['quantity_litre']} L',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          Text(
                            '₹${e['amount']}',
                            style: const TextStyle(
                              color: AppColors.primary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            }),
          ],
        ),
      ),
    );
  }
}
