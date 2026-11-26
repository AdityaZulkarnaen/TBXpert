import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:tbxpert/screens/auth/welcome_screen.dart';

// Membuka WelcomeScreen langsung, tanpa SplashScreen: splash memanggil Firebase
// yang belum di-init di test.
void main() {
  testWidgets('welcome screen routes to register', (WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(home: WelcomeScreen()));

    expect(find.text('TBExpert'), findsOneWidget);
    expect(find.text('Create an account'), findsOneWidget);
    expect(find.text('Already have an account?'), findsOneWidget);

    await tester.tap(find.text('Create an account'));
    await tester.pumpAndSettle();

    expect(find.text('Create Account'), findsOneWidget);
    expect(find.text('Hello!'), findsOneWidget);
  });
}
