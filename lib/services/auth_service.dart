import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

import 'user_profile_service.dart';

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
/// Google sign-in is wired to the real Firebase flow.
/// Email/password register and login now use Firebase Authentication and
/// write a user profile document to Firestore.
class AuthService {
  AuthService._();

  static final AuthService instance = AuthService._();

  final GoogleSignIn _googleSignIn = GoogleSignIn();
  final UserProfileService _userProfileService = UserProfileService.instance;

  /// Creates a Firebase Auth user and stores the initial profile in Firestore.
  Future<void> registerWithEmail({
    required String name,
    required String email,
    required String password,
  }) async {
    try {
      final credential = await FirebaseAuth.instance
          .createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );

      final user = credential.user;
      if (user == null) {
        throw AuthException('Registration failed. Please try again.');
      }

      await user.updateDisplayName(name.trim());
      await user.reload();

      await _userProfileService.createInitialProfile(
        user: user,
        name: name,
        provider: 'email',
      );
    } on FirebaseAuthException catch (e) {
      throw AuthException(_mapAuthError(e));
    } on FirebaseException catch (e) {
      throw AuthException(e.message ?? 'Failed to save user profile.');
    } catch (_) {
      throw AuthException('Registration failed. Please try again.');
    }
  }

  /// Signs in an existing Firebase Auth user with email and password.
  Future<void> loginWithEmail({
    required String email,
    required String password,
  }) async {
    try {
      await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
    } on FirebaseAuthException catch (e) {
      throw AuthException(_mapAuthError(e));
    } catch (_) {
      throw AuthException('Login failed. Please try again.');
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
      final userCredential =
          await FirebaseAuth.instance.signInWithCredential(credential);
      final user = userCredential.user;
      if (user != null) {
        await _userProfileService.upsertProfile(
          uid: user.uid,
          name: user.displayName ?? '',
          email: user.email ?? '',
          provider: 'google',
        );
      }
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

  String _mapAuthError(FirebaseAuthException error) {
    switch (error.code) {
      case 'email-already-in-use':
        return 'An account with this email already exists.';
      case 'invalid-email':
        return 'Please enter a valid email address.';
      case 'weak-password':
        return 'Password is too weak.';
      case 'user-not-found':
        return 'No account found for this email.';
      case 'wrong-password':
        return 'Incorrect email or password.';
      case 'invalid-credential':
        return 'Incorrect email or password.';
      case 'network-request-failed':
        return 'Network error. Please try again.';
      default:
        return error.message ?? 'Authentication failed.';
    }
  }
}
