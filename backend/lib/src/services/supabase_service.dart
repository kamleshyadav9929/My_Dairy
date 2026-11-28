import 'package:supabase/supabase.dart';
import '../config/env.dart';

class SupabaseService {
  final SupabaseClient client;

  SupabaseService(this.client);

  static SupabaseService? tryFromEnv(EnvConfig env) {
    if (env.supabaseUrl.isEmpty || env.supabaseServiceKey.isEmpty) {
      return null;
    }
    final client = SupabaseClient(
      env.supabaseUrl,
      env.supabaseServiceKey,
      authOptions: const AuthClientOptions(autoRefreshToken: false),
    );
    return SupabaseService(client);
  }
}
