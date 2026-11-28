import 'dart:async';
import '../config/env.dart';
import '../utils/json_response.dart';
import 'notification_service.dart';
import 'rate_service.dart';
import 'supabase_service.dart';

class AmcuEvent {
  final String type;
  final Map<String, dynamic> payload;
  AmcuEvent(this.type, this.payload);
}

class AmcuService {
  final SupabaseService? _supabase;
  final RateService _rateService;
  final NotificationService _notificationService;
  final EnvConfig _env;

  final StreamController<AmcuEvent> _eventController =
      StreamController<AmcuEvent>.broadcast();

  bool _connected = false;
  String? _lastError;

  AmcuService(
    this._supabase,
    this._rateService,
    this._notificationService,
    this._env,
  );

  Stream<AmcuEvent> get events => _eventController.stream;

  Future<void> initialize() async {
    _connected = _env.amcuEnabled;
    _eventController.add(AmcuEvent('status', getStatus()));
  }

  Map<String, dynamic> getStatus() {
    return {
      'enabled': _env.amcuEnabled,
      'connected': _connected,
      'port': _env.amcuPort,
      'baudRate': _env.amcuBaud,
      'lastError': _lastError,
    };
  }

  Future<Map<String, dynamic>> simulateEntry({
    required String customerId,
    required double quantity,
    required double fat,
    required double snf,
    String milkType = 'COW',
    String shift = 'M',
  }) async {
    final client = _supabase?.client;
    if (client == null) {
      throw StateError('Supabase not configured');
    }

    final customer = await client
        .from('customers')
        .select('id, amcu_customer_id, name')
        .eq('amcu_customer_id', customerId)
        .maybeSingle();

    if (customer == null) {
      throw ArgumentError('Customer with AMCU ID $customerId not found');
    }

    final rate = await _rateService.calculateRate(milkType, fat, snf);
    if (rate <= 0) {
      throw StateError('No active rate card matched $milkType Fat:$fat SNF:$snf');
    }

    final amount = _rateService.calculateAmount(quantity, rate);
    final date = getLocalDate();
    final now = DateTime.now();
    final time =
        '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}:${now.second.toString().padLeft(2, '0')}';

    final inserted = await client
        .from('milk_entries')
        .insert({
          'customer_id': customer['id'],
          'date': date,
          'time': time,
          'shift': shift,
          'milk_type': milkType,
          'quantity_litre': quantity,
          'fat': fat,
          'snf': snf,
          'rate_per_litre': rate,
          'amount': amount,
          'source': 'AMCU_SIMULATED',
        })
        .select()
        .single();

    final rawText =
        'CID:$customerId QTY:$quantity FAT:$fat SNF:$snf MILK:$milkType SHIFT:$shift END';
    await client.from('amcu_logs').insert({
      'raw_text': rawText,
      'parsed_ok': true,
    });

    final eventPayload = {
      'entry': inserted,
      'customer': customer,
    };
    _eventController.add(AmcuEvent('entry', eventPayload));

    // Create persistent notification & dispatch push
    await client.from('notifications').insert({
      'customer_id': customer['id'],
      'type': 'entry',
      'title': 'Milk Collection Recorded',
      'message':
          '${quantity.toStringAsFixed(2)}L $milkType (Fat ${fat.toStringAsFixed(1)}, SNF ${snf.toStringAsFixed(1)}) — INR ${amount.toStringAsFixed(2)}',
      'amount': amount,
      'entry_date': date,
      'reference_id': toInt(inserted['id']),
    });

    await _notificationService.sendToCustomer(
      customerId: customer['id'],
      title: 'Milk Collection Recorded',
      body: '${quantity.toStringAsFixed(2)}L • INR ${amount.toStringAsFixed(2)}',
      data: {'type': 'entry', 'entryId': inserted['id']},
    );

    return inserted;
  }

  Future<void> close() async {
    await _eventController.close();
  }
}
