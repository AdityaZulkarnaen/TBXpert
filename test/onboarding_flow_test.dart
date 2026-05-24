import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:tbxpert/screens/onboarding/onboarding_flow.dart';

Future<void> _advanceToCaregiverPage(
    WidgetTester tester, String roleLabel) async {
  await tester.tap(find.text('Get Started'));
  await tester.pumpAndSettle();

  await tester.tap(find.text(roleLabel));
  await tester.pumpAndSettle();
}

Future<void> _advanceToMicPage(WidgetTester tester, String roleLabel) async {
  await _advanceToCaregiverPage(tester, roleLabel);

  await tester.tap(find.text("I'll set this up later."));
  await tester.pumpAndSettle();
}

Widget _landingProbe(int initialIndex) {
  return MaterialApp(
    home: Scaffold(
      body: Center(child: Text('landing:$initialIndex')),
    ),
  );
}

void main() {
  testWidgets('cek routes to diagnose landing tab', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: OnboardingFlow(
          userUid: 'user-cek',
          requestMicrophonePermission: () async {},
          savePicEmail: ({required String uid, required String picEmail}) async {},
          landingBuilder: _landingProbe,
        ),
      ),
    );

    await _advanceToMicPage(tester, 'I want to check whether I may have TB');

    await tester.tap(find.text('Enable Microphone'));
    await tester.pumpAndSettle();

    expect(find.text('landing:1'), findsOneWidget);
  });

  testWidgets('sudah routes to home landing tab', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: OnboardingFlow(
          userUid: 'user-sudah',
          requestMicrophonePermission: () async {},
          savePicEmail: ({required String uid, required String picEmail}) async {},
          landingBuilder: _landingProbe,
        ),
      ),
    );

    await _advanceToMicPage(tester, 'I am already diagnosed with TB');

    await tester.tap(find.text('Enable Microphone'));
    await tester.pumpAndSettle();

    expect(find.text('landing:0'), findsOneWidget);
  });

  testWidgets('valid PIC email is saved and advances to mic page', (
      tester) async {
    String? savedUid;
    String? savedEmail;

    await tester.pumpWidget(
      MaterialApp(
        home: OnboardingFlow(
          userUid: 'user-valid',
          requestMicrophonePermission: () async {},
          savePicEmail: ({required String uid, required String picEmail}) async {
            savedUid = uid;
            savedEmail = picEmail;
          },
          landingBuilder: _landingProbe,
        ),
      ),
    );

    await _advanceToCaregiverPage(tester, 'I want to check whether I may have TB');

    await tester.enterText(find.byType(TextField), ' pic@example.com ');
    await tester.tap(find.text('Link with my caregiver'));
    await tester.pumpAndSettle();

    expect(savedUid, 'user-valid');
    expect(savedEmail, 'pic@example.com');
    expect(find.text('Ready for your first screening?'), findsOneWidget);
  });

  testWidgets('invalid PIC email is rejected', (tester) async {
    var saveCalls = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: OnboardingFlow(
          userUid: 'user-invalid',
          requestMicrophonePermission: () async {},
          savePicEmail: ({required String uid, required String picEmail}) async {
            saveCalls++;
          },
          landingBuilder: _landingProbe,
        ),
      ),
    );

    await _advanceToCaregiverPage(tester, 'I want to check whether I may have TB');

    await tester.enterText(find.byType(TextField), 'bad-email');
    await tester.tap(find.text('Link with my caregiver'));
    await tester.pump();

    expect(find.text("Enter your caregiver's email address."), findsOneWidget);
    expect(saveCalls, 0);
    expect(find.text('Better together\nwith a caregiver'), findsOneWidget);
  });

  testWidgets('skip PIC does not save email', (tester) async {
    var saveCalls = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: OnboardingFlow(
          userUid: 'user-skip',
          requestMicrophonePermission: () async {},
          savePicEmail: ({required String uid, required String picEmail}) async {
            saveCalls++;
          },
          landingBuilder: _landingProbe,
        ),
      ),
    );

    await _advanceToCaregiverPage(tester, 'I want to check whether I may have TB');

    await tester.tap(find.text("I'll set this up later."));
    await tester.pumpAndSettle();

    expect(saveCalls, 0);
    expect(find.text('Ready for your first screening?'), findsOneWidget);
  });
}
