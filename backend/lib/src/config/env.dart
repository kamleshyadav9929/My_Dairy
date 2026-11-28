import 'dart:io';
import 'package:dotenv/dotenv.dart';

class EnvConfig {
  late final int port;
  late final String supabaseUrl;
  late final String supabaseServiceKey;
  late final String jwtSecret;
  late final Duration jwtExpiresIn;
  late final String corsOrigin;
  late final bool amcuEnabled;
  late final String amcuPort;
  late final int amcuBaud;

  EnvConfig._();

  static EnvConfig load() {
    final env = DotEnv(includePlatformEnvironment: true, quiet: true);
    if (File('.env').existsSync()) {
      env.load(['.env']);
    }

    final config = EnvConfig._();
    config.port = int.tryParse(env['PORT'] ?? '') ?? 5000;
    config.supabaseUrl = env['SUPABASE_URL'] ?? '';
    config.supabaseServiceKey =
        env['SUPABASE_SERVICE_KEY'] ?? env['SUPABASE_KEY'] ?? '';
    config.jwtSecret = env['JWT_SECRET'] ?? 'your-secret-key';
    config.jwtExpiresIn = _parseDuration(env['JWT_EXPIRES_IN'] ?? '7d');
    config.corsOrigin = env['CORS_ORIGIN'] ?? '*';
    config.amcuEnabled = (env['AMCU_ENABLED'] ?? 'false') == 'true';
    config.amcuPort = env['AMCU_PORT'] ?? 'COM4';
    config.amcuBaud = int.tryParse(env['AMCU_BAUD'] ?? '') ?? 9600;
    return config;
  }

  static Duration _parseDuration(String raw) {
    final trimmed = raw.trim().toLowerCase();
    if (trimmed.endsWith('d')) {
      final days = int.tryParse(trimmed.substring(0, trimmed.length - 1)) ?? 7;
      return Duration(days: days);
    }
    if (trimmed.endsWith('h')) {
      final hours =
          int.tryParse(trimmed.substring(0, trimmed.length - 1)) ?? 24;
      return Duration(hours: hours);
    }
    return const Duration(days: 7);
  }
}

/// Returns local date formatted as YYYY-MM-DD.
String getLocalDate([DateTime? date]) {
  final d = (date ?? DateTime.now()).toLocal();
  final y = d.year.toString().padLeft(4, '0');
  final m = d.month.toString().padLeft(2, '0');
  final day = d.day.toString().padLeft(2, '0');
  return '$y-$m-$day';
}

/// Returns first day of current month formatted as YYYY-MM-DD.
String getFirstDayOfMonth([DateTime? date]) {
  final d = (date ?? DateTime.now()).toLocal();
  return getLocalDate(DateTime(d.year, d.month, 1));
}
