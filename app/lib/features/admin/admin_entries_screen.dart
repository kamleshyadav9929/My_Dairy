import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:skeletonizer/skeletonizer.dart';
import '../../core/network/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/pdf_helper.dart';
import '../../core/widgets/dairy_widgets.dart';

class AdminEntriesScreen extends StatefulWidget {
  const AdminEntriesScreen({super.key});

  @override
  State<AdminEntriesScreen> createState() => _AdminEntriesScreenState();
}

class _AdminEntriesScreenState extends State<AdminEntriesScreen> {
  bool _loading = true;
  List<Map<String, dynamic>> _entries = [];
  List<Map<String, dynamic>> _customers = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final results = await Future.wait([
        apiClient.get('/entries'),
        apiClient.get('/customers'),
      ]);
      if (mounted) {
        setState(() {
          _entries = ((results[0]['entries'] as List?) ?? [])
              .map((e) => Map<String, dynamic>.from(e as Map))
              .toList();
          _customers = ((results[1]['customers'] as List?) ?? [])
              .map((e) => Map<String, dynamic>.from(e as Map))
              .toList();
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _showAddEntryDialog() async {
    if (_customers.isEmpty) {
      showAppToast(context, 'Add a customer first.', isError: true);
      return;
    }
    dynamic selectedCustomerId = _customers.first['id'];
    String shift = 'M';
    String milkType = 'COW';
    final qtyCtrl = TextEditingController();
    final fatCtrl = TextEditingController(text: '4.2');
    final snfCtrl = TextEditingController(text: '8.5');

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          title: const Text('Record Milk Entry'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<dynamic>(
                  initialValue: selectedCustomerId,
                  decoration: const InputDecoration(labelText: 'Customer'),
                  items: _customers
                      .map(
                        (c) => DropdownMenuItem(
                          value: c['id'],
                          child: Text('${c['amcu_customer_id']} - ${c['name']}'),
                        ),
                      )
                      .toList(),
                  onChanged: (v) => setModalState(() => selectedCustomerId = v),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: shift,
                        decoration: const InputDecoration(labelText: 'Shift'),
                        items: const [
                          DropdownMenuItem(value: 'M', child: Text('Morning')),
                          DropdownMenuItem(value: 'E', child: Text('Evening')),
                        ],
                        onChanged: (v) => setModalState(() => shift = v ?? 'M'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: milkType,
                        decoration: const InputDecoration(labelText: 'Type'),
                        items: const [
                          DropdownMenuItem(value: 'COW', child: Text('COW')),
                          DropdownMenuItem(value: 'BUFFALO', child: Text('BUFFALO')),
                        ],
                        onChanged: (v) => setModalState(() => milkType = v ?? 'COW'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: qtyCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Quantity (Litres)'),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: fatCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Fat %'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: snfCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'SNF %'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () async {
                try {
                  await apiClient.post(
                    '/entries',
                    body: {
                      'customer_id': selectedCustomerId,
                      'shift': shift,
                      'milk_type': milkType,
                      'quantity_litre': double.tryParse(qtyCtrl.text) ?? 0,
                      'fat': double.tryParse(fatCtrl.text) ?? 0,
                      'snf': double.tryParse(snfCtrl.text) ?? 0,
                    },
                  );
                  if (ctx.mounted) Navigator.pop(ctx);
                  await _load();
                  if (mounted) showAppToast(context, 'Milk entry recorded.');
                } catch (e) {
                  if (mounted) showAppToast(context, e.toString(), isError: true);
                }
              },
              child: const Text('Save Entry'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Wrap(
              spacing: 10,
              runSpacing: 10,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  'Milk Entries',
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    OutlinedButton.icon(
                      onPressed: () async {
                        try {
                          final bytes = await apiClient.getBytes('/entries/export/pdf');
                          await PdfHelper.printOrSharePdf(bytes, 'daily-report.pdf');
                        } catch (e) {
                          if (mounted) showAppToast(context, e.toString(), isError: true);
                        }
                      },
                      icon: const Icon(LucideIcons.file_down, size: 18),
                      label: const Text('Daily PDF'),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton.icon(
                      onPressed: _showAddEntryDialog,
                      icon: const Icon(LucideIcons.plus, size: 18),
                      label: const Text('Add Entry'),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 16),
            Skeletonizer(
              enabled: _loading,
              child: Column(
                children: _entries.map((e) {
                  final c = (e['customers'] as Map?) ?? {};
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: DairyCard(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${c['name'] ?? 'Customer'} (#${c['amcu_customer_id'] ?? '-'})',
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleMedium
                                      ?.copyWith(fontSize: 14),
                                ),
                                Text(
                                  '${e['date']} • ${e['shift']} • ${e['milk_type']} • ${e['quantity_litre']}L • Fat ${e['fat']} / SNF ${e['snf']}',
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                          Text(
                            '₹${e['amount']}',
                            style: const TextStyle(
                              color: AppColors.primary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          IconButton(
                            onPressed: () async {
                              await apiClient.delete('/entries/${e['id']}');
                              await _load();
                            },
                            icon: const Icon(
                              LucideIcons.trash,
                              size: 18,
                              color: AppColors.danger,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
