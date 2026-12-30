import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:blood_gas_app/main.dart';

void main() {
  testWidgets('App starts on the splash screen', (WidgetTester tester) async {
    await tester.pumpWidget(const ProviderScope(child: BloodGasApp()));
    await tester.pump();
    expect(find.text('Blood Gas'), findsOneWidget);

    // Leave before the splash timer opens the dashboard, which needs a real database.
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 3));
  });
}
