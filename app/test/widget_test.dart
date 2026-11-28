import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mydairy/core/i18n/app_strings.dart';
import 'package:mydairy/main.dart';

void main() {
  testWidgets('MyDairyApp renders login screen', (WidgetTester tester) async {
    await tester.pumpWidget(const ProviderScope(child: MyDairyApp()));
    await tester.pumpAndSettle();

    expect(find.text('My Dairy'), findsOneWidget);
    expect(find.text('Sign In'), findsOneWidget);
  });

  test('AppStrings returns English and Hindi translations', () {
    expect(AppStrings.t(const Locale('en'), 'passbook'), 'Passbook');
    expect(AppStrings.t(const Locale('hi'), 'passbook'), 'पासबुक');
  });
}
