import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:telemedicine_fixed/main.dart';

void main() {
  testWidgets('Nabha Seva starts with the shared Material 3 theme', (
    tester,
  ) async {
    await tester.pumpWidget(const MyApp());
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('Nabha Seva'), findsOneWidget);
    expect(
      Theme.of(tester.element(find.text('Nabha Seva'))).useMaterial3,
      isTrue,
    );
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  });
}
