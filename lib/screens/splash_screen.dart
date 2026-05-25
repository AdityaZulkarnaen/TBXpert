import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'auth/welcome_screen.dart';
import 'main_shell.dart';

/// Branded launch screen. While it's shown we wait for Firebase Auth to restore
/// any persisted session (LOCAL persistence is the default on Android/iOS, so a
/// previously signed-in user stays signed in across app restarts) and then
/// route to the app shell or the welcome flow accordingly.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  /// Minimum time the splash stays up so the brand is actually visible even
  /// when the auth check resolves instantly.
  static const Duration _minDisplay = Duration(milliseconds: 1800);

  late final AnimationController _fade = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 700),
  )..forward();

  @override
  void initState() {
    super.initState();
    _bootstrap();
  }

  @override
  void dispose() {
    _fade.dispose();
    super.dispose();
  }

  Future<void> _bootstrap() async {
    // Kick off the auth-state restore and the minimum-display delay together,
    // then route once both have settled.
    final Future<User?> userFuture =
        FirebaseAuth.instance.authStateChanges().first;
    await Future<void>.delayed(_minDisplay);
    final User? user = await userFuture;
    if (!mounted) return;

    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) =>
            user != null ? const MainShell() : const WelcomeScreen(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Color(0xFFEBF4F6),
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
        systemNavigationBarColor: Color(0xFFEBF4F6),
        systemNavigationBarIconBrightness: Brightness.dark,
      ),
      child: Scaffold(
        backgroundColor: const Color(0xFFEBF4F6),
        body: Stack(
          children: [
            // Logo pinned to the exact screen center so it lines up with the
            // native launch splash for a seamless handoff (no double splash).
            Center(
              child: Image.asset(
                'assets/icon/Logo.png',
                width: 128,
                height: 128,
                fit: BoxFit.contain,
              ),
            ),
            // Brand text + loader fade in below, in the lower portion.
            Align(
              alignment: Alignment.bottomCenter,
              child: FadeTransition(
                opacity: _fade,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 72),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: const [
                      Text(
                        'Welcome to TBXpert',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF0E2E36),
                          letterSpacing: 0.3,
                        ),
                      ),
                      SizedBox(height: 24),
                      SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.6,
                          valueColor:
                              AlwaysStoppedAnimation<Color>(Color(0xFF09637E)),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
