import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import '../../core/network/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/pdf_helper.dart';
import '../../core/widgets/dairy_widgets.dart';

class AdminReportsScreen extends StatefulWidget {
  const AdminReportsScreen({super.key});

  @override
  State<AdminReportsScreen> createState() => _AdminReportsScreenState();
}

class _AdminReportsScreenState extends State<AdminReportsScreen> {
  List<Map<String, dynamic>> _customers = [];
  dynamic _selectedCustomerId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final res = await apiClient.get('/customers');
      if (mounted) {
        setState(() {
          _customers = ((res['customers'] as List?) ?? [])
              .map((e) => Map<String, dynamic>.from(e as Map))
              .toList();
          if (_customers.isNotEmpty) _selectedCustomerId = _customers.first['id'];
        });
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text('Reports & Passbooks', style: Theme.of(context).textTheme.headlineMedium),
        const SizedBox(height: 16),
        DairyCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Daily Collection Report', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 6),
              Text(
                'Generate today’s full milk collection PDF from the Dart backend.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 14),
              ElevatedButton.icon(
                onPressed: () async {
                  try {
                    final bytes = await apiClient.getBytes('/entries/export/pdf');
                    await PdfHelper.printOrSharePdf(bytes, 'daily-collection.pdf');
                  } catch (e) {
                    if (mounted) showAppToast(context, e.toString(), isError: true);
                  }
                },
                icon: const Icon(LucideIcons.printer, size: 18),
                label: const Text('Generate Daily PDF'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        DairyCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Customer Passbook Print', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 12),
              DropdownButtonFormField<dynamic>(
                initialValue: _selectedCustomerId,
                decoration: const InputDecoration(labelText: 'Select Customer'),
                items: _customers
                    .map(
                      (c) => DropdownMenuItem(
                        value: c['id'],
                        child: Text('${c['amcu_customer_id']} - ${c['name']}'),
                      ),
                    )
                    .toList(),
                onChanged: (v) => setState(() => _selectedCustomerId = v),
              ),
              const SizedBox(height: 14),
              OutlinedButton.icon(
                onPressed: _selectedCustomerId == null
                    ? null
                    : () async {
                        try {
                          final cust = _customers.firstWhere(
                            (c) => c['id'] == _selectedCustomerId,
                          );
                          final pb = await apiClient.get(
                            '/customers/$_selectedCustomerId/passbook',
                          );
                          final entries = ((pb['entries'] as List?) ?? []).map(
                            (e) => {
                              ...Map<String, dynamic>.from(e as Map),
                              'type': 'milk',
                              'credit': e['amount'],
                              'debit': 0,
                            },
                          );
                          final payments = ((pb['payments'] as List?) ?? []).map(
                            (p) => {
                              ...Map<String, dynamic>.from(p as Map),
                              'type': 'payment',
                              'credit': 0,
                              'debit': p['amount'],
                            },
                          );
                          final tx = [...entries, ...payments];
                          final bytes = await PdfHelper.buildPassbookPdf(
                            customerName: cust['name'].toString(),
                            amcuId: cust['amcu_customer_id'].toString(),
                            transactions: tx,
                            summary: {},
                          );
                          await PdfHelper.printOrSharePdf(
                            bytes,
                            'passbook-${cust['amcu_customer_id']}.pdf',
                          );
                        } catch (e) {
                          if (mounted) showAppToast(context, e.toString(), isError: true);
                        }
                      },
                icon: const Icon(LucideIcons.file_down, size: 18),
                label: const Text('Export Customer Passbook PDF'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class AdminSettingsScreen extends StatefulWidget {
  const AdminSettingsScreen({super.key});

  @override
  State<AdminSettingsScreen> createState() => _AdminSettingsScreenState();
}

class _AdminSettingsScreenState extends State<AdminSettingsScreen> {
  List<Map<String, dynamic>> _rateCards = [];
  List<Map<String, dynamic>> _resets = [];
  final _dairyNameCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final results = await Future.wait([
        apiClient.get('/settings'),
        apiClient.get('/settings/rate-cards'),
        apiClient.get('/settings/password-reset-requests'),
      ]);
      if (mounted) {
        final settings = (results[0]['settings'] as Map?) ?? {};
        _dairyNameCtrl.text = settings['dairy_name']?.toString() ?? 'My Dairy';
        setState(() {
          _rateCards = ((results[1]['rateCards'] as List?) ?? [])
              .map((e) => Map<String, dynamic>.from(e as Map))
              .toList();
          _resets = ((results[2]['requests'] as List?) ?? [])
              .map((e) => Map<String, dynamic>.from(e as Map))
              .toList();
        });
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text('Dairy Settings', style: Theme.of(context).textTheme.headlineMedium),
        const SizedBox(height: 16),
        DairyCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _dairyNameCtrl,
                decoration: const InputDecoration(labelText: 'Dairy Name'),
              ),
              const SizedBox(height: 12),
              ElevatedButton(
                onPressed: () async {
                  await apiClient.put(
                    '/settings',
                    body: {'dairy_name': _dairyNameCtrl.text.trim()},
                  );
                  if (mounted) showAppToast(context, 'Settings saved.');
                },
                child: const Text('Save Settings'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Text('Active Rate Cards', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        ..._rateCards.map(
          (rc) => Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: DairyCard(
              padding: const EdgeInsets.all(14),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '${rc['milk_type']} • Fat ${rc['min_fat']}-${rc['max_fat']} • SNF ${rc['min_snf']}-${rc['max_snf']}',
                  ),
                  Text(
                    '₹${rc['rate_per_litre']}/L',
                    style: const TextStyle(
                      color: AppColors.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (_resets.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text('Password Reset Requests', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          ..._resets.map(
            (r) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: DairyCard(
                padding: const EdgeInsets.all(14),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('${r['customer_name']} (${r['amcu_customer_id']})'),
                    StatusBadge(
                      label: (r['status'] ?? 'pending').toString(),
                      color: AppColors.amber,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}
