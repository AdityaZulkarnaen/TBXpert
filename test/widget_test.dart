import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:tbxpert/main.dart';

void main() {
  testWidgets('app opens the welcome screen and routes to register',
      (WidgetTester tester) async {
    await tester.pumpWidget(const TBXpertApp());

    expect(find.text('TBExpert'), findsOneWidget);
    expect(find.text('Create an account'), findsOneWidget);
    expect(find.text('Already have an account?'), findsOneWidget);

    await tester.tap(find.text('Create an account'));
    await tester.pumpAndSettle();

    expect(find.text('Create Account'), findsOneWidget);
    expect(find.text('Hello!'), findsOneWidget);
  });
}
