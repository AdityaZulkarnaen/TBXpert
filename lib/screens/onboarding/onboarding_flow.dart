import 'dart:ui';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../services/user_profile_service.dart';
import '../auth/auth_widgets.dart';
import '../main_shell.dart';

/// Why the user is here. Not persisted — it only decides which tab the app
/// opens on once onboarding finishes.
enum _UserRole { sudah, cek }

/// Post-registration onboarding. Four sequential pages:
/// hand intro → role → caregiver (PIC) email → enable microphone.
/// The selected role decides the landing tab: symptom-checkers open on the
/// mic / Diagnose screen, TB-treatment users open on the Home screen.
class OnboardingFlow extends StatefulWidget {
  const OnboardingFlow({
    super.key,
    this.userUid,
    this.savePicEmail,
    this.requestMicrophonePermission,
    this.landingBuilder,
  });

  /// Optional user id override used by widget tests.
  final String? userUid;

  /// Optional save hook used by tests; defaults to Firestore-backed storage.
  final Future<void> Function({required String uid, required String picEmail})?
      savePicEmail;

  /// Optional permission hook used by tests; defaults to the real mic prompt.
  final Future<void> Function()? requestMicrophonePermission;

  /// Optional landing builder used by tests to inspect the final route.
  final Widget Function(int initialIndex)? landingBuilder;

  @override
  State<OnboardingFlow> createState() => _OnboardingFlowState();
}

class _OnboardingFlowState extends State<OnboardingFlow> {
  final PageController _controller = PageController();
  final TextEditingController _caregiverEmail = TextEditingController();

  int _page = 0;
  _UserRole? _role;
  bool _finishing = false;
  bool _savingPicEmail = false;
  bool _hasPic = false;

  // Pages 1-3 carry the dot indicator (page 0 is the hero intro).
  static const int _stepCount = 3;

  @override
  void initState() {
    super.initState();
    _loadPicStatus();
  }

  @override
  void dispose() {
    _controller.dispose();
    _caregiverEmail.dispose();
    super.dispose();
  }

  void _goTo(int page) {
    _controller.animateToPage(
      page,
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeInOut,
    );
  }

  void _selectRole(_UserRole role) {
    setState(() => _role = role);
    _goTo(_hasPic ? 3 : 2);
  }

  Future<void> _loadPicStatus() async {
    final String? uid = widget.userUid ?? FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) {
      return;
    }

    try {
      final profile = await UserProfileService.instance.fetchProfile(uid);
      if (!mounted) return;
      setState(() {
        _hasPic = profile?.hasPic ?? false;
      });
    } catch (_) {
      // Ignore profile lookup failures; onboarding will fall back to manual input.
    }

    if (_hasPic && _page == 2) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _goTo(3);
      });
    }
  }

  Future<void> _linkCaregiver() async {
    final email = _caregiverEmail.text.trim();
    if (email.isEmpty || !_isValidEmail(email)) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text("Enter your caregiver's email address.")),
        );
      return;
    }
    final String? userUid = widget.userUid ?? FirebaseAuth.instance.currentUser?.uid;
    if (userUid == null) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Your session expired. Please sign in again.'),
          ),
        );
      return;
    }

    setState(() => _savingPicEmail = true);
    try {
      final Future<void> Function({required String uid, required String picEmail})
          savePicEmail =
          widget.savePicEmail ?? UserProfileService.instance.updatePicEmail;
      await savePicEmail(uid: userUid, picEmail: email);
      if (!mounted) return;
      _goTo(3);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Could not save PIC email. Please try again.'),
          ),
        );
    } finally {
      if (mounted) setState(() => _savingPicEmail = false);
    }
  }

  void _skipCaregiver() {
    _goTo(3);
  }

  Future<void> _finish() async {
    setState(() => _finishing = true);
    // Best-effort: surface the OS mic prompt; proceed regardless of choice so
    // the user is never stuck on onboarding.
    try {
      await (widget.requestMicrophonePermission ?? Permission.microphone.request)();
    } catch (_) {
      // ignore — the Diagnose screen re-requests when recording starts.
    }
    if (!mounted) return;
    final int landingIndex = _role == _UserRole.cek ? 1 : 0;
    final Widget Function(int initialIndex) landingBuilder =
        widget.landingBuilder ??
            ((initialIndex) => MainShell(initialIndex: initialIndex));
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(
        builder: (_) => landingBuilder(landingIndex),
      ),
      (route) => false,
    );
  }

  bool _isValidEmail(String v) =>
      RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v);

  @override
  Widget build(BuildContext context) {
    // All onboarding pages sit on a light background → dark status icons.
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
      ),
      child: Scaffold(
        backgroundColor: AuthStyles.background,
        body: Stack(
          children: [
            GestureDetector(
              onHorizontalDragEnd: (details) {
                final double velocity = details.primaryVelocity ?? 0;
                if (velocity > 220 && _page > 0) {
                  final int previousPage = (_hasPic && _page == 3) ? 1 : _page - 1;
                  _goTo(previousPage);
                }
              },
              child: PageView(
                controller: _controller,
                physics: const NeverScrollableScrollPhysics(),
                onPageChanged: (i) => setState(() => _page = i),
                children: [
                  _HandIntroPage(onNext: () => _goTo(1)),
                  _RolePage(onSelect: _selectRole),
                  _CaregiverPage(
                    controller: _caregiverEmail,
                    onLink: _linkCaregiver,
                    onSkip: _skipCaregiver,
                    loading: _savingPicEmail,
                  ),
                  _MicPage(
                    loading: _finishing,
                    onEnable: _finish,
                  ),
                ],
              ),
            ),
            if (_page >= 1)
              Positioned(
                left: 0,
                right: 0,
                bottom: 24 + MediaQuery.of(context).padding.bottom,
                child: _PageDots(count: _stepCount, active: _page - 1),
              ),
          ],
        ),
      ),
    );
  }
}

// ───────────────────────────── Page 0: hero intro ──────────────────────────

class _HandIntroPage extends StatelessWidget {
  const _HandIntroPage({required this.onNext});

  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final double topInset = MediaQuery.of(context).padding.top;
    return Stack(
      children: [
        // Hand pinned flush to the bottom edge, spanning the full screen width.
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: Image.asset(
            'assets/images/hand.png',
            width: double.infinity,
            fit: BoxFit.fitWidth,
            alignment: Alignment.bottomCenter,
          ),
        ),
        // Title near the top.
        Positioned(
          top: topInset + 56,
          left: 28,
          right: 28,
          child: const _HeroTitle(),
        ),
        // Primary action overlaid on the lower portion of the image.
        Positioned(
          left: 24,
          right: 24,
          bottom: _bottomActionInset(context),
          child: GradientButton(label: 'Get Started', onPressed: onNext),
        ),
      ],
    );
  }
}

class _HeroTitle extends StatelessWidget {
  const _HeroTitle();

  @override
  Widget build(BuildContext context) {
    return RichText(
      textAlign: TextAlign.center,
      text: const TextSpan(
        style: TextStyle(color: AuthStyles.heading, height: 1.15),
        children: [
          TextSpan(
            text: 'Start your\n',
            style: TextStyle(fontSize: 40, fontWeight: FontWeight.w600),
          ),
          TextSpan(
            text: 'Treatment\n',
            style: TextStyle(fontSize: 52, fontWeight: FontWeight.w900),
          ),
          TextSpan(
            text: 'In One App',
            style: TextStyle(fontSize: 40, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

// ───────────────────────────── Page 1: role ────────────────────────────────

class _RolePage extends StatelessWidget {
  const _RolePage({required this.onSelect});

  final void Function(_UserRole) onSelect;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 36),
        child: Stack(
          children: [
            Column(
              children: [
                const Spacer(flex: 2),
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 340),
                    child: Image.asset(
                      'assets/images/role.png',
                      fit: BoxFit.contain,
                    ),
                  ),
                ),
                const Spacer(flex: 6),
              ],
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: _bottomActionInset(context),
              child: Column(
                children: [
                  const FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      'What brings you to TBExpert?',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w800,
                        color: AuthStyles.heading,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    "We'll customize the app based on your needs.",
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 15, color: AuthStyles.subtle),
                  ),
                  const SizedBox(height: 20),
                  GradientButton(
                    label: 'I am already diagnosed with TB',
                    onPressed: () => onSelect(_UserRole.sudah),
                  ),
                  const SizedBox(height: 14),
                  GradientButton(
                    label: 'I want to check whether I may have TB',
                    onPressed: () => onSelect(_UserRole.cek),
                  ),
                  const SizedBox(height: 12),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ──────────────────────────── Page 2: caregiver ────────────────────────────

class _CaregiverPage extends StatelessWidget {
  const _CaregiverPage({
    required this.controller,
    required this.onLink,
    required this.onSkip,
    required this.loading,
  });

  final TextEditingController controller;
  final VoidCallback onLink;
  final VoidCallback onSkip;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: Colors.white,
      child: Stack(
        children: [
          // Blurred half-circle radiating a blue glow from the top edge.
          // The box is stretched wider than the screen (negative left/right)
          // so the centered circle can spill past both horizontal edges.
          const Positioned(
            top: -500,
            left: -400,
            right: -400,
            child: Center(child: _RadiatingGlow()),
          ),
          SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 36),
              child: Stack(
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SizedBox(height: 36),
                      const Text(
                        'Better together\nwith a caregiver',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 34,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                          height: 1.2,
                        ),
                      ),
                      const SizedBox(height: 14),
                      const Text(
                        'Connect with a family member or someone that you '
                        'trust for better support.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 14,
                          color: Colors.white70,
                          height: 1.5,
                        ),
                      ),
                      const Spacer(),
                    ],
                  ),
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: _bottomActionInset(context),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _WhiteEmailField(controller: controller),
                        const SizedBox(height: 16),
                        GradientButton(
                          label: 'Link with my caregiver',
                          loading: loading,
                          onPressed: onLink,
                        ),
                        const SizedBox(height: 14),
                        Center(
                          child: TextButton(
                            onPressed: onSkip,
                            child: const Text(
                              "I'll set this up later.",
                              style: TextStyle(
                                color: AuthStyles.heading,
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Large, heavily-blurred teal circle used as the radiating background glow
/// on the caregiver page.
class _RadiatingGlow extends StatelessWidget {
  const _RadiatingGlow();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 1050,
      height: 1050,
      child: Stack(
        alignment: Alignment.center,
        children: [
          ImageFiltered(
            imageFilter: ImageFilter.blur(sigmaX: 45, sigmaY: 45),
            child: Container(
              width: 1080,
              height: 1080,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    Color(0x660B7C90),
                    Color(0x220B7C90),
                    Color(0x000B7C90),
                  ],
                  stops: [0.45, 0.75, 1],
                ),
              ),
            ),
          ),
          Container(
            width: 780,
            height: 780,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [
                  Color(0xFF0B7C90),
                  Color(0x880B7C90),
                  Color(0x000B7C90),
                ],
                stops: [0.55, 0.78, 1],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _WhiteEmailField extends StatelessWidget {
  const _WhiteEmailField({required this.controller});

  final TextEditingController controller;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      keyboardType: TextInputType.emailAddress,
      style: const TextStyle(fontSize: 15, color: AuthStyles.heading),
      decoration: InputDecoration(
        hintText: "Caregiver's email",
        hintStyle: TextStyle(color: Colors.grey.shade400, fontSize: 15),
        filled: true,
        fillColor: Colors.white,
        isDense: true,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
        border: _border(Colors.grey.shade300),
        enabledBorder: _border(Colors.transparent),
        focusedBorder: _border(AuthStyles.accent),
      ),
    );
  }

  OutlineInputBorder _border(Color color) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: color, width: 1.4),
      );
}

// ─────────────────────────────── Page 3: mic ───────────────────────────────

class _MicPage extends StatelessWidget {
  const _MicPage({
    required this.loading,
    required this.onEnable,
  });

  final bool loading;
  final VoidCallback onEnable;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 36),
        child: Stack(
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Spacer(flex: 2),
                const Center(child: _MicGlyph()),
                const Spacer(flex: 3),
              ],
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: _bottomActionInset(context),
              child: Column(
                children: [
                  const FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      'Ready for your first screening?',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: AuthStyles.heading,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'TBExpert uses advanced AI to analyze your cough patterns '
                    'through your microphone for a non-invasive initial screening.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13.5,
                      color: AuthStyles.subtle,
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 20),
                  GradientButton(
                    label: 'Enable Microphone',
                    loading: loading,
                    onPressed: onEnable,
                  ),
                  const SizedBox(height: 12),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MicGlyph extends StatelessWidget {
  const _MicGlyph();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 180,
      height: 180,
      decoration: BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: AuthStyles.accent.withValues(alpha: 0.18),
            blurRadius: 48,
            spreadRadius: 8,
          ),
        ],
      ),
      child: Center(
        child: SvgPicture.asset(
          'assets/icon/mic.svg',
          width: 96,
          height: 96,
          colorFilter: const ColorFilter.mode(
            AuthStyles.accent,
            BlendMode.srcIn,
          ),
        ),
      ),
    );
  }
}

// ──────────────────────────────── shared ───────────────────────────────────

class _OnboardingBackButton extends StatelessWidget {
  const _OnboardingBackButton({required this.onTap, required this.light});

  final VoidCallback onTap;
  final bool light;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: light ? Colors.white24 : Colors.white,
      shape: const CircleBorder(),
      elevation: light ? 0 : 1,
      shadowColor: Colors.black12,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: 40,
          height: 40,
          child: Icon(
            Icons.arrow_back_ios_new_rounded,
            size: 18,
            color: light ? Colors.white : AuthStyles.accent,
          ),
        ),
      ),
    );
  }
}

class _PageDots extends StatelessWidget {
  const _PageDots({required this.count, required this.active});

  final int count;
  final int active;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(count, (i) {
        final bool isActive = i == active;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          margin: const EdgeInsets.symmetric(horizontal: 4),
          width: isActive ? 26 : 8,
          height: 8,
          decoration: BoxDecoration(
            color: isActive ? AuthStyles.accent : const Color(0xFFBFD3D8),
            borderRadius: BorderRadius.circular(4),
          ),
        );
      }),
    );
  }
}

double _bottomActionInset(BuildContext context) {
  final double inset = MediaQuery.of(context).padding.bottom;
  return inset + 24 + 8 + 12;
}
