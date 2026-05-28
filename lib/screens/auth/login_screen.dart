import 'package:flutter/material.dart';

import '../../services/auth_service.dart';
import '../main_shell.dart';
import 'auth_widgets.dart';
import 'register_screen.dart';

/// Login screen. Email/password login uses Firebase Auth; the Google button
/// performs a real OAuth sign-in.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();

  bool _obscurePassword = true;
  bool _rememberMe = false;
  bool _submitting = false;
  bool _googleLoading = false;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _submitting = true);
    try {
      await AuthService.instance.loginWithEmail(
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
      MaterialPageRoute<void>(builder: (_) => const MainShell()),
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
                      'Log In',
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
                  'Welcome back!',
                  style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w800,
                    color: AuthStyles.heading,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Enter your Credential to log in',
                  style: TextStyle(fontSize: 14, color: AuthStyles.subtle),
                ),
                const SizedBox(height: 24),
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
                  validator: (v) => (v == null || v.isEmpty)
                      ? 'Please enter your password'
                      : null,
                ),
                const SizedBox(height: 12),
                _buildRememberRow(),
                const SizedBox(height: 24),
                GradientButton(
                  label: 'Log in',
                  loading: _submitting,
                  onPressed: _submit,
                ),
                const SizedBox(height: 20),
                const OrDivider(),
                const SizedBox(height: 20),
                GoogleButton(
                  label: 'Log in with Google',
                  loading: _googleLoading,
                  onPressed: _google,
                ),
                const SizedBox(height: 28),
                Center(child: _buildCreateLink()),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildRememberRow() {
    return Row(
      children: [
        SizedBox(
          width: 22,
          height: 22,
          child: Checkbox(
            value: _rememberMe,
            onChanged: (v) => setState(() => _rememberMe = v ?? false),
            activeColor: AuthStyles.accent,
            visualDensity: VisualDensity.compact,
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
          ),
        ),
        const SizedBox(width: 10),
        const Text(
          'Remember me',
          style: TextStyle(fontSize: 13, color: AuthStyles.heading),
        ),
        const Spacer(),
        GestureDetector(
          onTap: () => _showSnack('Password reset is not available yet.'),
          child: const Text(
            'Forgot password?',
            style: TextStyle(
              fontSize: 13,
              color: AuthStyles.accent,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCreateLink() {
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        const Text(
          "Don't have an account? ",
          style: TextStyle(fontSize: 14, color: AuthStyles.heading),
        ),
        GestureDetector(
          onTap: () => Navigator.of(context).pushReplacement(
            MaterialPageRoute<void>(builder: (_) => const RegisterScreen()),
          ),
          child: const Text(
            'Create Account',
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
