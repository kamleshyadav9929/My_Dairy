import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:skeletonizer/skeletonizer.dart';
import '../../core/network/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/dairy_widgets.dart';

class AdminCustomersScreen extends StatefulWidget {
  const AdminCustomersScreen({super.key});

  @override
  State<AdminCustomersScreen> createState() => _AdminCustomersScreenState();
}

class _AdminCustomersScreenState extends State<AdminCustomersScreen> {
  bool _loading = true;
  List<Map<String, dynamic>> _customers = [];
  String _search = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final res = await apiClient.get(
        '/customers',
        query: _search.isEmpty ? null : {'search': _search},
      );
      if (mounted) {
        setState(() {
          _customers = ((res['customers'] as List?) ?? [])
              .map((e) => Map<String, dynamic>.from(e as Map))
              .toList();
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _showCustomerDialog([Map<String, dynamic>? existing]) async {
    final amcuCtrl = TextEditingController(
      text: existing?['amcu_customer_id']?.toString() ?? '',
    );
    final nameCtrl = TextEditingController(
      text: existing?['name']?.toString() ?? '',
    );
    final phoneCtrl = TextEditingController(
      text: existing?['phone']?.toString() ?? '',
    );
    final villageCtrl = TextEditingController(
      text: existing?['village']?.toString() ?? '',
    );
    String milkType = existing?['default_milk_type']?.toString() ?? 'COW';

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          title: Text(existing == null ? 'Add Customer' : 'Edit Customer'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: amcuCtrl,
                  decoration: const InputDecoration(labelText: 'AMCU ID'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: 'Full Name'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: phoneCtrl,
                  decoration: const InputDecoration(labelText: 'Phone'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: villageCtrl,
                  decoration: const InputDecoration(labelText: 'Village'),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: milkType,
                  decoration: const InputDecoration(labelText: 'Default Milk'),
                  items: const [
                    DropdownMenuItem(value: 'COW', child: Text('COW')),
                    DropdownMenuItem(value: 'BUFFALO', child: Text('BUFFALO')),
                  ],
                  onChanged: (v) => setModalState(() => milkType = v ?? 'COW'),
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
                  final body = {
                    'amcu_customer_id': amcuCtrl.text.trim(),
                    'name': nameCtrl.text.trim(),
                    'phone': phoneCtrl.text.trim(),
                    'village': villageCtrl.text.trim(),
                    'default_milk_type': milkType,
                  };
                  if (existing == null) {
                    await apiClient.post('/customers', body: body);
                  } else {
                    await apiClient.put('/customers/${existing['id']}', body: body);
                  }
                  if (ctx.mounted) Navigator.pop(ctx);
                  await _load();
                  if (mounted) {
                    showAppToast(
                      context,
                      existing == null ? 'Customer added.' : 'Customer updated.',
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
    return Scaffold(
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Customers',
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                ElevatedButton.icon(
                  onPressed: () => _showCustomerDialog(),
                  icon: const Icon(LucideIcons.user_plus, size: 18),
                  label: const Text('Add Customer'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              decoration: const InputDecoration(
                hintText: 'Search by name, AMCU ID, or phone...',
                prefixIcon: Icon(LucideIcons.search, size: 18),
              ),
              onChanged: (val) {
                _search = val;
                _load();
              },
            ),
            const SizedBox(height: 16),
            Skeletonizer(
              enabled: _loading,
              child: Column(
                children: _customers.map((c) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: DairyCard(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        children: [
                          CircleAvatar(
                            backgroundColor:
                                AppColors.primary.withValues(alpha: 0.12),
                            child: Text(
                              (c['amcu_customer_id'] ?? '#').toString(),
                              style: const TextStyle(
                                color: AppColors.primary,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  (c['name'] ?? '').toString(),
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleMedium
                                      ?.copyWith(fontSize: 15),
                                ),
                                Text(
                                  '${c['phone'] ?? '-'} • ${c['village'] ?? '-'} • ${c['default_milk_type'] ?? 'COW'}',
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: 'Edit',
                            onPressed: () => _showCustomerDialog(c),
                            icon: const Icon(LucideIcons.pencil, size: 18),
                          ),
                          IconButton(
                            tooltip: 'Delete',
                            onPressed: () async {
                              await apiClient.delete('/customers/${c['id']}');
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
