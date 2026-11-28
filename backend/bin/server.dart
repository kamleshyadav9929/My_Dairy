import 'dart:io';
import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart' as shelf_io;
import 'package:shelf_cors_headers/shelf_cors_headers.dart';
import 'package:shelf_router/shelf_router.dart';
import 'package:mydairy_backend/src/config/env.dart';
import 'package:mydairy_backend/src/routes/advance_routes.dart';
import 'package:mydairy_backend/src/routes/amcu_routes.dart';
import 'package:mydairy_backend/src/routes/auth_routes.dart';
import 'package:mydairy_backend/src/routes/customer_portal_routes.dart';
import 'package:mydairy_backend/src/routes/customer_routes.dart';
import 'package:mydairy_backend/src/routes/entry_routes.dart';
import 'package:mydairy_backend/src/routes/notification_routes.dart';
import 'package:mydairy_backend/src/routes/payment_routes.dart';
import 'package:mydairy_backend/src/routes/settings_routes.dart';
import 'package:mydairy_backend/src/services/amcu_service.dart';
import 'package:mydairy_backend/src/services/notification_service.dart';
import 'package:mydairy_backend/src/services/pdf_service.dart';
import 'package:mydairy_backend/src/services/rate_service.dart';
import 'package:mydairy_backend/src/services/supabase_service.dart';
import 'package:mydairy_backend/src/utils/json_response.dart';

Handler buildAppHandler(
  EnvConfig env, {
  SupabaseService? supabase,
}) {
  final rateService = RateService(supabase);
  final pdfService = PdfService();
  final notificationService = NotificationService(supabase);
  final amcuService = AmcuService(
    supabase,
    rateService,
    notificationService,
    env,
  );
  amcuService.initialize();

  final api = Router();

  api.get('/health', (Request request) {
    return jsonOk({
      'status': 'ok',
      'runtime': 'dart',
      'timestamp': DateTime.now().toUtc().toIso8601String(),
      'database': supabase != null ? 'supabase' : 'unconfigured',
      'amcu': amcuService.getStatus(),
      'notifications': {'provider': 'expo', 'ready': true},
    });
  });

  api.mount('/auth', AuthRoutes(supabase, env).router.call);
  api.mount('/customers', CustomerRoutes(supabase, env).router.call);
  api.mount('/customer', CustomerPortalRoutes(supabase, env).router.call);
  api.mount(
    '/entries',
    EntryRoutes(supabase, rateService, pdfService, notificationService, env)
        .router
        .call,
  );
  api.mount(
    '/payments',
    PaymentRoutes(supabase, notificationService, env).router.call,
  );
  api.mount('/advances', AdvanceRoutes(supabase, env).router.call);
  api.mount('/settings', SettingsRoutes(supabase, rateService, env).router.call);
  api.mount('/amcu', AmcuRoutes(supabase, amcuService, env).router.call);
  api.mount(
    '/notifications',
    NotificationRoutes(notificationService, env).router.call,
  );

  final root = Router();
  root.mount('/api', api.call);

  return const Pipeline()
      .addMiddleware(logRequests())
      .addMiddleware(corsHeaders())
      .addHandler(root.call);
}

Future<void> main(List<String> args) async {
  final env = EnvConfig.load();
  final supabase = SupabaseService.tryFromEnv(env);
  if (supabase == null) {
    stderr.writeln(
      'Warning: SUPABASE_URL or SUPABASE_SERVICE_KEY not set. Health endpoint will run, DB endpoints will return 500.',
    );
  }

  final handler = buildAppHandler(env, supabase: supabase);
  final server = await shelf_io.serve(handler, InternetAddress.anyIPv4, env.port);
  print('MyDairy Dart backend listening on http://${server.address.host}:${server.port}');
}
