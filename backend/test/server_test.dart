import 'dart:convert';
import 'package:dart_jsonwebtoken/dart_jsonwebtoken.dart';
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';
import 'package:mydairy_backend/src/config/env.dart';
import 'package:mydairy_backend/src/services/rate_service.dart';
import '../bin/server.dart';

void main() {
  group('RateService', () {
    test('matches rate card by milk type, fat, and snf range', () {
      final cards = [
        {
          'milk_type': 'COW',
          'min_fat': 3.5,
          'max_fat': 4.5,
          'min_snf': 8.0,
          'max_snf': 9.0,
          'rate_per_litre': 42.5,
        },
        {
          'milk_type': 'BUFFALO',
          'min_fat': 6.0,
          'max_fat': 8.0,
          'min_snf': 8.5,
          'max_snf': 10.0,
          'rate_per_litre': 64.0,
        },
      ];

      expect(RateService.matchRateCard(cards, 'COW', 4.0, 8.5), 42.5);
      expect(RateService.matchRateCard(cards, 'BUFFALO', 6.5, 9.0), 64.0);
      expect(RateService.matchRateCard(cards, 'COW', 2.5, 8.5), 0.0);
    });
  });

  group('Server routes', () {
    final env = EnvConfig.load();
    final handler = buildAppHandler(env);

    test('GET /api/health returns ok with dart runtime', () async {
      final res = await handler(
        Request('GET', Uri.parse('http://localhost/api/health')),
      );
      expect(res.statusCode, 200);
      final body = jsonDecode(await res.readAsString()) as Map<String, dynamic>;
      expect(body['status'], 'ok');
      expect(body['runtime'], 'dart');
    });

    test('GET /api/customers rejects unauthenticated requests', () async {
      final res = await handler(
        Request('GET', Uri.parse('http://localhost/api/customers/')),
      );
      expect(res.statusCode, 401);
    });

    test('GET /api/customers rejects customer role token', () async {
      final token = JWT({'id': 1, 'role': 'customer'}).sign(
        SecretKey(env.jwtSecret),
      );
      final res = await handler(
        Request(
          'GET',
          Uri.parse('http://localhost/api/customers/'),
          headers: {'authorization': 'Bearer $token'},
        ),
      );
      expect(res.statusCode, 403);
    });
  });
}
