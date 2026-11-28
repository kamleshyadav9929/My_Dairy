import '../utils/json_response.dart';
import 'supabase_service.dart';

class RateService {
  final SupabaseService? _supabase;
  List<Map<String, dynamic>>? _rateCardsCache;
  Map<String, dynamic>? _settingsCache;
  DateTime _cacheExpiry = DateTime.fromMillisecondsSinceEpoch(0);
  static const Duration _cacheTtl = Duration(minutes: 1);

  RateService(this._supabase);

  Future<List<Map<String, dynamic>>> loadRateCards() async {
    if (_rateCardsCache != null && DateTime.now().isBefore(_cacheExpiry)) {
      return _rateCardsCache!;
    }
    final client = _supabase?.client;
    if (client == null) return [];

    try {
      final data = await client
          .from('rate_cards')
          .select('*')
          .eq('is_active', true)
          .order('milk_type')
          .order('min_fat');

      _rateCardsCache = List<Map<String, dynamic>>.from(data);
      _cacheExpiry = DateTime.now().add(_cacheTtl);
      return _rateCardsCache!;
    } catch (e) {
      print('Error loading rate cards: $e');
      return [];
    }
  }

  Future<Map<String, dynamic>> loadSettings() async {
    if (_settingsCache != null && DateTime.now().isBefore(_cacheExpiry)) {
      return _settingsCache!;
    }
    final client = _supabase?.client;
    if (client == null) return {};

    try {
      final data = await client.from('settings').select('key, value');
      final map = <String, dynamic>{};
      for (final row in data) {
        map[row['key'].toString()] = row['value'];
      }
      _settingsCache = map;
      _cacheExpiry = DateTime.now().add(_cacheTtl);
      return map;
    } catch (e) {
      print('Error loading settings: $e');
      return {};
    }
  }

  /// Pure rate calculation against a list of rate cards (useful for unit tests too).
  static double matchRateCard(
    List<Map<String, dynamic>> cards,
    String milkType,
    double fat,
    double snf,
  ) {
    for (final card in cards) {
      if (card['milk_type'] != milkType) continue;
      final minFat = card['min_fat'] == null ? null : toDouble(card['min_fat']);
      final maxFat = card['max_fat'] == null ? null : toDouble(card['max_fat']);
      final minSnf = card['min_snf'] == null ? null : toDouble(card['min_snf']);
      final maxSnf = card['max_snf'] == null ? null : toDouble(card['max_snf']);

      final fatOk =
          (minFat == null || fat >= minFat) && (maxFat == null || fat < maxFat);
      final snfOk =
          (minSnf == null || snf >= minSnf) && (maxSnf == null || snf < maxSnf);

      if (fatOk && snfOk) {
        return toDouble(card['rate_per_litre']);
      }
    }
    return 0.0;
  }

  Future<double> calculateRate(String milkType, double fat, double snf) async {
    final cards = await loadRateCards();
    return matchRateCard(cards, milkType, fat, snf);
  }

  double calculateAmount(double quantityLitre, double ratePerLitre) {
    return (quantityLitre * ratePerLitre * 100).round() / 100.0;
  }

  void clearCache() {
    _rateCardsCache = null;
    _settingsCache = null;
    _cacheExpiry = DateTime.fromMillisecondsSinceEpoch(0);
  }
}
