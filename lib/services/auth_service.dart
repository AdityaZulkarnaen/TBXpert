import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

/// Thrown for recoverable auth failures so the UI can surface a friendly
/// message instead of a raw exception.
class AuthException implements Exception {
  final String message;
  AuthException(this.message);

  @override
  String toString() => message;
}

/// Authentication entry point for the app.
///
/// Google sign-in is wired to the real Firebase flow. Email/password
/// register & login are mocked in-memory for now (no backend), so accounts
/// only persist for the lifetime of the running app.
class AuthService {
  AuthService._();

  static final AuthService instance = AuthService._();

  final GoogleSignIn _googleSignIn = GoogleSignIn();

  /// In-memory mock user store: lowercased email -> password.
  final Map<String, String> _mockUsers = <String, String>{};

  /// Mocked registration. Simulates a short network delay and rejects
  /// duplicate emails.
  Future<void> registerWithEmail({
    required String name,
    required String email,
    required String password,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 700));
    final key = email.trim().toLowerCase();
    if (_mockUsers.containsKey(key)) {
      throw AuthException('An account with this email already exists.');
    }
    _mockUsers[key] = password;
  }

  /// Mocked login. Accepts any account registered this session; if the email
  /// is unknown it is treated as a valid demo account so the flow is testable.
  Future<void> loginWithEmail({
    required String email,
    required String password,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 700));
    final key = email.trim().toLowerCase();
    final stored = _mockUsers[key];
    if (stored != null && stored != password) {
      throw AuthException('Incorrect email or password.');
    }
  }

  /// Real Google OAuth via Firebase. Returns false if the user cancelled the
  /// Google account picker.
  Future<bool> signInWithGoogle() async {
    try {
      final GoogleSignInAccount? account = await _googleSignIn.signIn();
      if (account == null) return false; // user cancelled

      final GoogleSignInAuthentication auth = await account.authentication;
      final credential = GoogleAuthProvider.credential(
        idToken: auth.idToken,
        accessToken: auth.accessToken,
      );
      await FirebaseAuth.instance.signInWithCredential(credential);
      return true;
    } on FirebaseAuthException catch (e) {
      throw AuthException(e.message ?? 'Google sign-in failed.');
    } catch (_) {
      throw AuthException('Google sign-in failed. Please try again.');
    }
  }

  Future<void> signOut() async {
    await FirebaseAuth.instance.signOut();
    await _googleSignIn.signOut();
  }
}
