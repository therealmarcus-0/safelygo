import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/models.dart';

/// What the app needs to know about the login state.
///  signedOut = show the login screen
///  signedIn  = show the app
///  recovery  = the person just proved their email with a reset code and
///              must now choose a new password
enum AuthStatus { signedOut, signedIn, recovery }

/// Which kind of emailed code the person is entering.
enum CodeKind { signUp, recovery }

/// Everything the login screens need. The screens only use this list, so the
/// tests can swap in a fake that never touches the internet.
abstract class AuthService {
  AuthStatus get currentStatus;
  Stream<AuthStatus> get statusChanges;
  String? get currentEmail;

  Future<void> signIn({required String email, required String password});

  /// Returns true if the person is signed in right away, or false if Supabase
  /// emailed a code that must be entered first (when "Confirm email" is on).
  Future<bool> signUp({required String name, required String email, required String password});

  /// Emails a 6-digit reset code. Gives no hint whether the email has an account.
  Future<void> sendRecoveryCode(String email);

  Future<void> verifyCode({required String email, required String code, required CodeKind kind});

  Future<void> setNewPassword(String password);

  Future<void> signOut();
}

class SupabaseAuthService implements AuthService {
  SupabaseAuthService(this._client);
  final SupabaseClient _client;

  GoTrueClient get _auth => _client.auth;

  @override
  AuthStatus get currentStatus =>
      _auth.currentSession == null ? AuthStatus.signedOut : AuthStatus.signedIn;

  @override
  Stream<AuthStatus> get statusChanges => _auth.onAuthStateChange.map((state) {
        if (state.event == AuthChangeEvent.passwordRecovery) return AuthStatus.recovery;
        return state.session == null ? AuthStatus.signedOut : AuthStatus.signedIn;
      });

  @override
  String? get currentEmail => _auth.currentUser?.email;

  @override
  Future<void> signIn({required String email, required String password}) {
    return _guard(() => _auth.signInWithPassword(email: email.trim(), password: password));
  }

  @override
  Future<bool> signUp({required String name, required String email, required String password}) {
    return _guard(() async {
      final res = await _auth.signUp(
        email: email.trim(),
        password: password,
        data: {'full_name': name.trim()}, // the database trigger copies this into profiles
      );
      return res.session != null;
    });
  }

  @override
  Future<void> sendRecoveryCode(String email) {
    return _guard(() => _auth.resetPasswordForEmail(email.trim()));
  }

  @override
  Future<void> verifyCode({required String email, required String code, required CodeKind kind}) {
    return _guard(() => _auth.verifyOTP(
          email: email.trim(),
          token: code.trim(),
          type: kind == CodeKind.recovery ? OtpType.recovery : OtpType.signup,
        ));
  }

  @override
  Future<void> setNewPassword(String password) {
    return _guard(() => _auth.updateUser(UserAttributes(password: password)));
  }

  @override
  Future<void> signOut() => _guard(() => _auth.signOut());

  /// Runs a login call and turns every failure into a message that is safe to
  /// show. Passwords and codes are never logged or printed.
  Future<T> _guard<T>(Future<T> Function() call) async {
    try {
      return await call();
    } on AuthException catch (e) {
      throw FriendlyException(_friendly(e));
    } on FriendlyException {
      rethrow;
    } catch (_) {
      throw const FriendlyException('Could not reach the server. Check your connection and try again.');
    }
  }

  String _friendly(AuthException e) {
    final m = e.message.toLowerCase();
    if (m.contains('invalid login')) return 'Wrong email or password.';
    if (m.contains('not confirmed')) return 'Please confirm your email first. Check your inbox.';
    if (m.contains('already registered') || m.contains('already been registered')) {
      return 'That email already has an account. Try logging in.';
    }
    if (m.contains('rate limit') || m.contains('too many') || e.statusCode == '429') {
      return 'Too many tries. Please wait a minute and try again.';
    }
    if (m.contains('expired') || m.contains('invalid') && m.contains('token')) {
      return 'That code is wrong or has expired.';
    }
    if (m.contains('same password') || m.contains('different from the old')) {
      return 'Choose a password you have not used before.';
    }
    if (m.contains('weak') || m.contains('at least')) {
      return 'That password is too weak. Use at least 8 characters.';
    }
    return 'Something went wrong. Please try again.';
  }
}
