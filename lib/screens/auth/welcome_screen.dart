import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'auth_widgets.dart';
import 'login_screen.dart';
import 'register_screen.dart';

/// Onboarding / landing screen: hero image of clasped hands with the brand
/// title, then the value proposition and the primary call-to-action.
class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final double imageHeight = size.height * 0.56;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
      ),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Color(0xFF09637E),
                Color(0xFFFFFFFF),
              ],
              stops: [0.4, 0.6],
            ),
          ),
          child: Stack(
            children: [
              const Positioned.fill(
                child: IgnorePointer(
                  child: _RadiateGlowLayer(),
                ),
              ),
              // Hero image pinned to the top, fading into the white content.
              Positioned(
                top: 160,
                left: 0,
                right: 0,
                child: SizedBox(
                  height: imageHeight,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Image.asset(
                        'assets/images/tangan.png',
                        fit: BoxFit.fitWidth,
                        alignment: Alignment.topCenter,
                      ),
                    ],
                  ),
                ),
              ),

              // Brand title near the top of the image.
              Positioned(
                top: MediaQuery.of(context).padding.top + 28,
                left: 0,
                right: 0,
                child: Column(
                  children: [
                    const Text(
                      'TBExpert',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 30,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.5,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Container(width: 90, height: 2, color: Colors.white70),
                  ],
                ),
              ),

              // Bottom content.
              Align(
                alignment: Alignment.bottomCenter,
                child: SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Your trusted partner to\nrecovery',
                          style: TextStyle(
                            fontSize: 26,
                            fontWeight: FontWeight.w800,
                            color: AuthStyles.heading,
                            height: 1.2,
                          ),
                        ),
                        const SizedBox(height: 14),
                        const Text(
                          "Detect symptoms from a single cough, track your "
                          "daily meds, and consult our AI assistant. We'll guide "
                          "you every step of the way to a full recovery",
                          style: TextStyle(
                            fontSize: 14,
                            color: AuthStyles.subtle,
                            height: 1.5,
                          ),
                        ),
                        const SizedBox(height: 28),
                        GradientButton(
                          label: 'Create an account',
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => const RegisterScreen(),
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        Center(
                          child: TextButton(
                            onPressed: () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => const LoginScreen(),
                              ),
                            ),
                            child: const Text(
                              'Already have an account?',
                              style: TextStyle(
                                color: AuthStyles.accent,
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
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
      ),
    );
  }
}

class _RadiateGlowLayer extends StatelessWidget {
  const _RadiateGlowLayer();

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: const [
        _BlurCircle(
          size: 180,
          top: 70,
          left: -30,
        ),
        _BlurCircle(
          size: 200,
          top: 200,
          right: -40,
        ),
        _BlurCircle(
          size: 170,
          top: 310,
          left: -20,
        ),
      ],
    );
  }
}

class _BlurCircle extends StatelessWidget {
  const _BlurCircle({
    required this.size,
    this.top,
    this.left,
    this.right,
    this.bottom,
  });

  final double size;
  final double? top;
  final double? left;
  final double? right;
  final double? bottom;

  @override
  Widget build(BuildContext context) {
    return Positioned(
      top: top,
      left: left,
      right: right,
      bottom: bottom,
      child: ImageFiltered(
        imageFilter: ImageFilter.blur(sigmaX: 40, sigmaY: 40),
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.white.withValues(alpha: 0.38),
            boxShadow: [
              BoxShadow(
                color: Colors.white.withValues(alpha: 0.38),
                blurRadius: 80,
                spreadRadius: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
