import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import '../../core/network/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/dairy_widgets.dart';

class AdminPaymentsScreen extends StatefulWidget {
  const AdminPaymentsScreen({super.key});

  @override
  State<AdminPaymentsScreen> createState() => _AdminPaymentsScreenState();
}

class _AdminPaymentsScreenState extends State<AdminPaymentsScreen> {
  List<Map<String, dynamic>> _payments = [];
  List<Map<String, dynamic>> _advances = [];
  List<Map<String, dynamic>> _customers = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final results = await Future.wait([
        apiClient.get('/payments'),
        apiClient.get('/advances'),
        apiClient.get('/customers'),
      ]);
      if (mounted) {
        setState(() {
          _payments = ((results[0]['payments'] as List?) ?? [])
              .map((e) => Map<String, dynamic>.from(e as Map))
              .toList();
          _advances = ((results[1]['advances'] as List?) ?? [])
              .map((e) => Map<String, dynamic>.from(e as Map))
              .toList();
          _customers = ((results[2]['customers'] as List?) ?? [])
              .map((e) => Map<String, dynamic>.from(e as Map))
              .toList();
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _showAddDialog({required bool isAdvance}) async {
    if (_customers.isEmpty) return;
    dynamic customerId = _customers.first['id'];
    final amtCtrl = TextEditingController();
    final noteCtrl = TextEditingController();
    String mode = 'CASH';

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          title: Text(isAdvance ? 'Record Advance' : 'Record Payment'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<dynamic>(
                initialValue: customerId,
                decoration: const InputDecoration(labelText: 'Customer'),
                items: _customers
                    .map(
                      (c) => DropdownMenuItem(
                        value: c['id'],
                        child: Text('${c['amcu_customer_id']} - ${c['name']}'),
                      ),
                    )
                    .toList(),
                onChanged: (v) => setModalState(() => customerId = v),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: amtCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Amount (INR)'),
              ),
              if (!isAdvance) ...[
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: mode,
                  decoration: const InputDecoration(labelText: 'Payment Mode'),
                  items: const [
                    DropdownMenuItem(value: 'CASH', child: Text('CASH')),
                    DropdownMenuItem(value: 'UPI', child: Text('UPI')),
                    DropdownMenuItem(value: 'BANK', child: Text('BANK')),
                  ],
                  onChanged: (v) => setModalState(() => mode = v ?? 'CASH'),
                ),
              ],
              const SizedBox(height: 10),
              TextField(
                controller: noteCtrl,
                decoration: const InputDecoration(labelText: 'Notes'),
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
                  final amt = double.tryParse(amtCtrl.text) ?? 0;
                  if (isAdvance) {
                    await apiClient.post(
                      '/advances',
                      body: {
                        'customer_id': customerId,
                        'amount': amt,
                        'note': noteCtrl.text.trim(),
                      },
                    );
                  } else {
                    await apiClient.post(
                      '/payments',
                      body: {
                        'customer_id': customerId,
                        'amount': amt,
                        'payment_mode': mode,
                        'notes': noteCtrl.text.trim(),
                      },
                    );
                  }
                  if (ctx.mounted) Navigator.pop(ctx);
                  await _load();
                  if (mounted) {
                    showAppToast(
                      context,
                      isAdvance ? 'Advance recorded.' : 'Payment recorded.',
                    );
                  }
                } catch (e) {
                  if (mounted) showAppToast(context, e.toString(), isError: true);
                }
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Payments & Advances',
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                  Row(
                    children: [
                      OutlinedButton.icon(
                        onPressed: () => _showAddDialog(isAdvance: true),
                        icon: const Icon(LucideIcons.hand_coins, size: 16),
                        label: const Text('Advance'),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton.icon(
                        onPressed: () => _showAddDialog(isAdvance: false),
                        icon: const Icon(LucideIcons.plus, size: 16),
                        label: const Text('Pay'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const TabBar(
              tabs: [
                Tab(text: 'Payments'),
                Tab(text: 'Advances'),
              ],
            ),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : TabBarView(
                      children: [
                        _buildList(_payments, isAdvance: false),
                        _buildList(_advances, isAdvance: true),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildList(List<Map<String, dynamic>> items, {required bool isAdvance}) {
    if (items.isEmpty) {
      return EmptyStateView(
        icon: LucideIcons.indian_rupee,
        title: isAdvance ? 'No advances' : 'No payments',
        subtitle: 'Recorded transactions will appear here.',
      );
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: items.length,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (context, index) {
          final item = items[index];
          final cust = (item['customers'] as Map?) ?? {};
          return DairyCard(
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
                        '${item['date']} • ${isAdvance ? (item['status'] ?? 'active') : (item['payment_mode'] ?? 'CASH')}',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                Text(
                  '₹${item['amount']}',
                  style: const TextStyle(
                    color: AppColors.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
