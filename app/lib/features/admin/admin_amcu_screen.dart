import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import '../../core/network/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/dairy_widgets.dart';

class AdminAmcuScreen extends StatefulWidget {
  const AdminAmcuScreen({super.key});

  @override
  State<AdminAmcuScreen> createState() => _AdminAmcuScreenState();
}

class _AdminAmcuScreenState extends State<AdminAmcuScreen> {
  Map<String, dynamic> _status = {};
  List<Map<String, dynamic>> _logs = [];
  final _cidCtrl = TextEditingController(text: '1001');
  final _qtyCtrl = TextEditingController(text: '10');
  final _fatCtrl = TextEditingController(text: '4.5');
  final _snfCtrl = TextEditingController(text: '8.5');
  String _milkType = 'COW';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final results = await Future.wait([
        apiClient.get('/amcu/status'),
        apiClient.get('/amcu/logs'),
      ]);
      if (mounted) {
        setState(() {
          _status = Map<String, dynamic>.from(results[0]['status'] as Map? ?? {});
          _logs = ((results[1]['logs'] as List?) ?? [])
              .map((e) => Map<String, dynamic>.from(e as Map))
              .toList();
        });
      }
    } catch (_) {}
  }

  Future<void> _simulate() async {
    try {
      await apiClient.post(
        '/amcu/simulate',
        body: {
          'customerId': _cidCtrl.text.trim(),
          'quantity': double.tryParse(_qtyCtrl.text) ?? 0,
          'fat': double.tryParse(_fatCtrl.text) ?? 0,
          'snf': double.tryParse(_snfCtrl.text) ?? 0,
          'milkType': _milkType,
        },
      );
      await _load();
      if (mounted) showAppToast(context, 'AMCU entry simulated.');
    } catch (e) {
      if (mounted) showAppToast(context, e.toString(), isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final connected = _status['connected'] == true;
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text('AMCU Live & Simulator', style: Theme.of(context).textTheme.headlineMedium),
        const SizedBox(height: 16),
        DairyCard(
          child: Row(
            children: [
              Icon(
                LucideIcons.cpu,
                color: connected ? AppColors.primary : AppColors.amber,
                size: 28,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      connected ? 'Serial Connected' : 'Serial Standby',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    Text(
                      'Port: ${_status['port'] ?? 'COM4'} • Baud: ${_status['baudRate'] ?? 9600}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              StatusBadge(
                label: connected ? 'ONLINE' : 'OFFLINE',
                color: connected ? AppColors.primary : AppColors.amber,
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        DairyCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Simulate AMCU Packet', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _cidCtrl,
                      decoration: const InputDecoration(labelText: 'AMCU ID'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: _milkType,
                      decoration: const InputDecoration(labelText: 'Milk Type'),
                      items: const [
                        DropdownMenuItem(value: 'COW', child: Text('COW')),
                        DropdownMenuItem(value: 'BUFFALO', child: Text('BUFFALO')),
                      ],
                      onChanged: (v) => setState(() => _milkType = v ?? 'COW'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _qtyCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Qty (L)'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: _fatCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Fat'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: _snfCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'SNF'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              ElevatedButton.icon(
                onPressed: _simulate,
                icon: const Icon(LucideIcons.play, size: 18),
                label: const Text('Simulate Entry'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Text('Recent AMCU Logs', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        ..._logs.take(15).map(
          (log) => Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: DairyCard(
              padding: const EdgeInsets.all(12),
              child: Text(
                (log['raw_text'] ?? '').toString(),
                style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
