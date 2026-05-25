import 'dart:ui';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/user_profile_service.dart';
import 'auth/auth_widgets.dart';

/// Sub-page to link a Person In Contact (PIC). Visually mirrors the onboarding
/// caregiver page: a radiating teal glow over a white background with the form
/// pinned to the lower portion. Returns `true` to the caller once a PIC is
/// saved so the profile can show a confirmation.
class AddPicScreen extends StatefulWidget {
  const AddPicScreen({super.key, this.initialProfile});

  /// When editing/replacing an existing PIC, prefills the form.
  final ({
    String? name,
    String? email,
    String? relation,
    String? startTime,
    String? endTime,
  })? initialProfile;

  @override
  State<AddPicScreen> createState() => _AddPicScreenState();
}

class _AddPicScreenState extends State<AddPicScreen> {
  final TextEditingController _name = TextEditingController();
  final TextEditingController _email = TextEditingController();
  final TextEditingController _relation = TextEditingController();

  TimeOfDay _start = const TimeOfDay(hour: 8, minute: 0);
  TimeOfDay _end = const TimeOfDay(hour: 22, minute: 0);
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialProfile;
    if (initial != null) {
      _name.text = initial.name ?? '';
      _email.text = initial.email ?? '';
      _relation.text = initial.relation ?? '';
      _start = _parseTime(initial.startTime) ?? _start;
      _end = _parseTime(initial.endTime) ?? _end;
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _relation.dispose();
    super.dispose();
  }

  bool _isValidEmail(String v) =>
      RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v);

  TimeOfDay? _parseTime(String? value) {
    if (value == null) return null;
    final parts = value.split(':');
    if (parts.length != 2) return null;
    final h = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    if (h == null || m == null) return null;
    return TimeOfDay(hour: h, minute: m);
  }

  String _formatTime(TimeOfDay t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  Future<void> _pickTime({required bool isStart}) async {
    final TimeOfDay? picked = await showTimePicker(
      context: context,
      initialTime: isStart ? _start : _end,
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: const ColorScheme.light(primary: AuthStyles.accent),
        ),
        child: child!,
      ),
    );
    if (picked == null) return;
    setState(() {
      if (isStart) {
        _start = picked;
      } else {
        _end = picked;
      }
    });
  }

  void _toast(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    final email = _email.text.trim();
    final relation = _relation.text.trim();

    if (name.isEmpty) {
      _toast("Enter your contact's name.");
      return;
    }
    if (!_isValidEmail(email)) {
      _toast("Enter a valid email address.");
      return;
    }

    final String? uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) {
      _toast('Your session expired. Please sign in again.');
      return;
    }

    setState(() => _saving = true);
    try {
      await UserProfileService.instance.updatePic(
        uid: uid,
        picName: name,
        picEmail: email,
        picRelation: relation.isEmpty ? 'Caregiver' : relation,
        picStartTime: _formatTime(_start),
        picEndTime: _formatTime(_end),
      );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      _toast('Could not save the contact. Please try again.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
      ),
      child: Scaffold(
        backgroundColor: Colors.white,
        body: Stack(
          children: [
            const Positioned(
              top: -500,
              left: -400,
              right: -400,
              child: Center(child: _RadiatingGlow()),
            ),
            SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: _GlassBackButton(
                        onTap: () => Navigator.of(context).maybePop(),
                      ),
                    ),
                    const SizedBox(height: 24),
                    const Text(
                      'Add a Person\nIn Contact',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 32,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                        height: 1.2,
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Connect with a family member or someone you trust '
                      'for better support during your treatment.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 14,
                        color: Colors.white70,
                        height: 1.5,
                      ),
                    ),
                    const SizedBox(height: 36),
                    AuthField(
                      label: 'Name',
                      hint: 'e.g. Max Verstappen',
                      controller: _name,
                    ),
                    const SizedBox(height: 14),
                    AuthField(
                      label: 'Email',
                      hint: "Contact's email",
                      controller: _email,
                      keyboardType: TextInputType.emailAddress,
                    ),
                    const SizedBox(height: 14),
                    AuthField(
                      label: 'Relation',
                      hint: 'e.g. Siblings, Parent, Friend',
                      controller: _relation,
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: _TimeField(
                            label: 'Available from',
                            value: _formatTime(_start),
                            onTap: () => _pickTime(isStart: true),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _TimeField(
                            label: 'Until',
                            value: _formatTime(_end),
                            onTap: () => _pickTime(isStart: false),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 28),
                    GradientButton(
                      label: 'Save contact',
                      loading: _saving,
                      onPressed: _save,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Labelled, tappable field that opens a time picker.
class _TimeField extends StatelessWidget {
  const _TimeField({
    required this.label,
    required this.value,
    required this.onTap,
  });

  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: AuthStyles.heading,
          ),
        ),
        const SizedBox(height: 8),
        Material(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    value,
                    style: const TextStyle(
                      fontSize: 15,
                      color: AuthStyles.heading,
                    ),
                  ),
                  const Icon(
                    Icons.access_time_rounded,
                    size: 18,
                    color: AuthStyles.accent,
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Translucent circular back button that reads well over the glow.
class _GlassBackButton extends StatelessWidget {
  const _GlassBackButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white24,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: const SizedBox(
          width: 40,
          height: 40,
          child: Icon(
            Icons.arrow_back_ios_new_rounded,
            size: 18,
            color: Colors.white,
          ),
        ),
      ),
    );
  }
}

/// Large, heavily-blurred teal circle used as the radiating background glow,
/// matching the onboarding caregiver page.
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
