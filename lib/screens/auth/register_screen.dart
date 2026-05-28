import 'package:flutter/material.dart';

import '../../services/auth_service.dart';
import '../onboarding/onboarding_flow.dart';
import 'auth_widgets.dart';
import 'login_screen.dart';

/// Account creation screen. Email/password registration uses Firebase Auth;
/// the Google button performs a real OAuth sign-in.
class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();

  bool _obscurePassword = true;
  bool _obscureConfirm = true;
  bool _agreed = false;
  bool _submitting = false;
  bool _googleLoading = false;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (!_agreed) {
      _showSnack('Please accept the Terms and Conditions to continue.');
      return;
    }
    setState(() => _submitting = true);
    try {
      await AuthService.instance.registerWithEmail(
        name: _name.text.trim(),
        email: _email.text.trim(),
        password: _password.text,
      );
      _goToApp();
    } on AuthException catch (e) {
      _showSnack(e.message);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _google() async {
    setState(() => _googleLoading = true);
    try {
      final ok = await AuthService.instance.signInWithGoogle();
      if (ok) _goToApp();
    } on AuthException catch (e) {
      _showSnack(e.message);
    } finally {
      if (mounted) setState(() => _googleLoading = false);
    }
  }

  void _goToApp() {
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => const OnboardingFlow()),
      (route) => false,
    );
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AuthStyles.background,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const AuthBackButton(),
                    const Spacer(),
                    const Text(
                      'Create Account',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: AuthStyles.accent,
                      ),
                    ),
                    const Spacer(),
                    const SizedBox(width: 40),
                  ],
                ),
                const SizedBox(height: 22),
                const Text(
                  'Hello!',
                  style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w800,
                    color: AuthStyles.heading,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Get started with a registered account',
                  style: TextStyle(fontSize: 14, color: AuthStyles.subtle),
                ),
                const SizedBox(height: 24),
                AuthField(
                  label: 'Full Name',
                  hint: 'Enter your full name',
                  controller: _name,
                  validator: (v) => (v == null || v.trim().isEmpty)
                      ? 'Please enter your name'
                      : null,
                ),
                const SizedBox(height: 16),
                AuthField(
                  label: 'Email',
                  hint: 'example@gmail.com',
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  validator: _validateEmail,
                ),
                const SizedBox(height: 16),
                AuthField(
                  label: 'Password',
                  hint: '••••••••••',
                  controller: _password,
                  obscure: _obscurePassword,
                  isPassword: true,
                  onToggleObscure: () =>
                      setState(() => _obscurePassword = !_obscurePassword),
                  validator: (v) => (v == null || v.length < 6)
                      ? 'Password must be at least 6 characters'
                      : null,
                ),
                const SizedBox(height: 16),
                AuthField(
                  label: 'Confirm Password',
                  hint: '••••••••••',
                  controller: _confirm,
                  obscure: _obscureConfirm,
                  isPassword: true,
                  onToggleObscure: () =>
                      setState(() => _obscureConfirm = !_obscureConfirm),
                  validator: (v) =>
                      v != _password.text ? 'Passwords do not match' : null,
                ),
                const SizedBox(height: 16),
                _buildTermsRow(),
                const SizedBox(height: 24),
                GradientButton(
                  label: 'Create account',
                  loading: _submitting,
                  onPressed: _submit,
                ),
                const SizedBox(height: 20),
                const OrDivider(),
                const SizedBox(height: 20),
                GoogleButton(
                  label: 'Sign in with Google',
                  loading: _googleLoading,
                  onPressed: _google,
                ),
                const SizedBox(height: 20),
                Center(child: _buildSignInLink()),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTermsRow() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        SizedBox(
          width: 22,
          height: 22,
          child: Checkbox(
            value: _agreed,
            onChanged: (v) => setState(() => _agreed = v ?? false),
            activeColor: AuthStyles.accent,
            visualDensity: VisualDensity.compact,
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
          ),
        ),
        const SizedBox(width: 10),
        const Expanded(
          child: Text.rich(
            TextSpan(
              style: TextStyle(fontSize: 13, color: AuthStyles.heading),
              children: [
                TextSpan(text: 'I agree to the '),
                TextSpan(
                  text: 'Terms and Conditions',
                  style: TextStyle(
                    color: AuthStyles.accent,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSignInLink() {
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        const Text(
          'Already have an account? ',
          style: TextStyle(fontSize: 14, color: AuthStyles.heading),
        ),
        GestureDetector(
          onTap: () => Navigator.of(context).pushReplacement(
            MaterialPageRoute<void>(builder: (_) => const LoginScreen()),
          ),
          child: const Text(
            'Sign in',
            style: TextStyle(
              fontSize: 14,
              color: AuthStyles.accent,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }

  String? _validateEmail(String? v) {
    if (v == null || v.trim().isEmpty) return 'Please enter your email';
    final ok = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v.trim());
    return ok ? null : 'Enter a valid email address';
  }
}
