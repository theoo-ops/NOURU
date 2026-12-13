import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:nouru_backend/nouru_backend/nouru_backend.dart';

const String _googleServerClientId = String.fromEnvironment(
  'GOOGLE_SERVER_CLIENT_ID',
  defaultValue:
      '60573726500-ikcgeldm4kr5otqs2li9736bumqjsrjk.apps.googleusercontent.com',
);

enum AuthAction { google, email, reset }

/// Lightweight signed-in user summary exposed to UI and tests.
class AuthUser {
  const AuthUser({
    required this.uid,
    this.displayName,
    this.email,
    this.photoUrl,
  });

  final String uid;
  final String? displayName;
  final String? email;
  final String? photoUrl;
}

/// Firebase Authentication (Email/Password + Google Sign-In) state for NOURU.
class AuthProvider extends ChangeNotifier {
  AuthProvider({FirebaseAuth? auth, ProfileService? profiles})
      : _auth = auth ?? FirebaseAuth.instance,
        _profiles = profiles ?? ProfileService(),
        _onTestGoogleSignIn = null,
        _onTestEmailSignIn = null,
        _onTestEmailSignUp = null,
        _onTestPasswordReset = null,
        _onTestSignOut = null {
    _applyFirebaseUser(_auth!.currentUser);
    if (_auth.currentUser != null) {
      unawaited(_ensureProfileBestEffort(_auth.currentUser!));
    }
    _authSub = _auth.authStateChanges().listen((user) {
      _applyFirebaseUser(user);
      if (user != null) {
        unawaited(_ensureProfileBestEffort(user));
      }
      notifyListeners();
    });
  }

  /// Test-only constructor that avoids touching Firebase platform channels.
  @visibleForTesting
  AuthProvider.test({
    Future<AuthUser?> Function()? onSignIn,
    Future<AuthUser?> Function(String email, String password)? onEmailSignIn,
    Future<AuthUser?> Function(String name, String email, String password)?
        onEmailSignUp,
    Future<void> Function(String email)? onPasswordReset,
    Future<void> Function()? onSignOut,
  })  : _auth = null,
        _profiles = null,
        _onTestGoogleSignIn = onSignIn,
        _onTestEmailSignIn = onEmailSignIn,
        _onTestEmailSignUp = onEmailSignUp,
        _onTestPasswordReset = onPasswordReset,
        _onTestSignOut = onSignOut;

  final FirebaseAuth? _auth;
  final ProfileService? _profiles;
  final Future<AuthUser?> Function()? _onTestGoogleSignIn;
  final Future<AuthUser?> Function(String email, String password)?
      _onTestEmailSignIn;
  final Future<AuthUser?> Function(String name, String email, String password)?
      _onTestEmailSignUp;
  final Future<void> Function(String email)? _onTestPasswordReset;
  final Future<void> Function()? _onTestSignOut;

  StreamSubscription<User?>? _authSub;
  Future<void>? _googleInit;

  AuthUser? _user;
  AuthAction? _pendingAction;
  String? _errorMessage;

  bool get isSignedIn => _user != null;
  bool get isLoading => _pendingAction != null;
  bool get isGoogleLoading => _pendingAction == AuthAction.google;
  bool get isEmailLoading => _pendingAction == AuthAction.email;
  bool get isResetLoading => _pendingAction == AuthAction.reset;
  String? get errorMessage => _errorMessage;
  String? get uid => _user?.uid;
  String? get displayName => _user?.displayName;
  String? get email => _user?.email;
  String? get photoUrl => _user?.photoUrl;
  List<String> get providerIds =>
      _auth?.currentUser?.providerData.map((p) => p.providerId).toList() ??
      const [];
  bool get hasPasswordProvider => providerIds.contains('password');
  bool get hasGoogleProvider => providerIds.contains('google.com');

  Future<void> refreshUser() async {
    final user = _auth?.currentUser;
    if (user == null) return;
    await user.reload();
    _applyFirebaseUser(_auth?.currentUser);
    notifyListeners();
  }

  Future<bool> signInWithGoogle() {
    return _runAction(AuthAction.google, () async {
      if (_auth == null) {
        final user = await _onTestGoogleSignIn?.call();
        _user = user;
        return user != null;
      }

      final UserCredential credential;
      if (kIsWeb) {
        // Web uses popup so DWDS doesn't hang waiting for google_sign_in web init.
        final googleProvider = GoogleAuthProvider()
          ..setCustomParameters({'prompt': 'select_account'});
        credential = await _auth.signInWithPopup(googleProvider);
      } else {
        await _ensureGoogleSignInInitialized();
        final account = await GoogleSignIn.instance.authenticate();
        final idToken = account.authentication.idToken;
        if (idToken == null) {
          _errorMessage = 'Google sign-in did not return an ID token.';
          return false;
        }
        credential = await _auth.signInWithCredential(
          GoogleAuthProvider.credential(idToken: idToken),
        );
      }

      return _completeFirebaseSignIn(credential.user);
    });
  }

  Future<bool> signInWithEmail({
    required String email,
    required String password,
  }) {
    final trimmed = email.trim();
    return _runAction(AuthAction.email, () async {
      if (_auth == null) {
        final user = await _onTestEmailSignIn?.call(trimmed, password);
        _user = user;
        return user != null;
      }

      final credential = await _auth.signInWithEmailAndPassword(
        email: trimmed,
        password: password,
      );
      return _completeFirebaseSignIn(credential.user);
    });
  }

  Future<bool> signUpWithEmail({
    required String name,
    required String email,
    required String password,
  }) {
    final trimmedName = name.trim();
    final trimmedEmail = email.trim();
    return _runAction(AuthAction.email, () async {
      if (_auth == null) {
        final user =
            await _onTestEmailSignUp?.call(trimmedName, trimmedEmail, password);
        _user = user;
        return user != null;
      }

      final credential = await _auth.createUserWithEmailAndPassword(
        email: trimmedEmail,
        password: password,
      );
      final created = credential.user;
      if (created == null) {
        _errorMessage = 'Account created without a Firebase user.';
        return false;
      }

      await created.updateDisplayName(trimmedName);
      await created.reload();
      final fresh = _auth.currentUser ?? created;
      return _completeFirebaseSignIn(fresh);
    });
  }

  Future<bool> sendPasswordReset(String email) {
    final trimmed = email.trim();
    return _runAction(AuthAction.reset, () async {
      if (_auth == null) {
        await _onTestPasswordReset?.call(trimmed);
        return true;
      }
      await _auth.sendPasswordResetEmail(email: trimmed);
      return true;
    });
  }

  Future<void> signOut() async {
    _errorMessage = null;
    if (_auth == null) {
      await _onTestSignOut?.call();
      _user = null;
      notifyListeners();
      return;
    }

    try {
      if (!kIsWeb && _googleInit != null) {
        await GoogleSignIn.instance.signOut();
      }
    } catch (e) {
      debugPrint('Google sign-out warning: $e');
    }

    await _auth.signOut();
    _user = null;
    notifyListeners();
  }

  void clearError() {
    if (_errorMessage == null) return;
    _errorMessage = null;
    notifyListeners();
  }

  Future<void> reauthenticateWithPassword(String password) async {
    final user = _auth?.currentUser;
    final userEmail = user?.email;
    if (user == null || userEmail == null) throw NotSignedInException();
    await user.reauthenticateWithCredential(
      EmailAuthProvider.credential(email: userEmail, password: password),
    );
  }

  Future<void> reauthenticateWithGoogle() async {
    final user = _auth?.currentUser;
    if (user == null) throw NotSignedInException();
    if (kIsWeb) {
      final googleProvider = GoogleAuthProvider()
        ..setCustomParameters({'prompt': 'select_account'});
      await user.reauthenticateWithPopup(googleProvider);
    } else {
      await _ensureGoogleSignInInitialized();
      final account = await GoogleSignIn.instance.authenticate();
      final idToken = account.authentication.idToken;
      if (idToken == null) {
        throw StateError('Google sign-in did not return an ID token.');
      }
      await user.reauthenticateWithCredential(
        GoogleAuthProvider.credential(idToken: idToken),
      );
    }
  }

  Future<void> deleteAccount() async {
    if (_auth == null) {
      await _onTestSignOut?.call();
      _user = null;
      notifyListeners();
      return;
    }
    await AccountService().deleteAccount();
    try {
      if (!kIsWeb && _googleInit != null) {
        await GoogleSignIn.instance.signOut();
      }
    } catch (e) {
      debugPrint('Google sign-out warning after delete: $e');
    }
    _user = null;
    _errorMessage = null;
    notifyListeners();
  }

  Future<void> _ensureGoogleSignInInitialized() async {
    final existing = _googleInit;
    if (existing != null) return existing;
    final init = GoogleSignIn.instance.initialize(
      serverClientId: _googleServerClientId,
    );
    _googleInit = init;
    try {
      await init;
    } catch (_) {
      _googleInit = null;
      rethrow;
    }
  }

  Future<bool> _completeFirebaseSignIn(User? user) async {
    if (user == null) {
      _errorMessage = 'Sign-in completed without a Firebase user.';
      return false;
    }
    await _profiles?.ensureProfile(user);
    _applyFirebaseUser(user);
    return true;
  }

  Future<bool> _runAction(
    AuthAction action,
    Future<bool> Function() body,
  ) async {
    if (_pendingAction != null) return false;

    _pendingAction = action;
    _errorMessage = null;
    notifyListeners();

    try {
      return await body();
    } on GoogleSignInException catch (e) {
      if (e.code != GoogleSignInExceptionCode.canceled) {
        _errorMessage = e.description ?? 'Google sign-in failed (${e.code.name}).';
      }
      return false;
    } on FirebaseAuthException catch (e) {
      if (e.code != 'popup-closed-by-user' &&
          e.code != 'cancelled-popup-request') {
        _errorMessage = _friendlyAuthError(e);
      }
      return false;
    } catch (e) {
      debugPrint('Auth error ($action): $e');
      _errorMessage = 'Something went wrong. Please try again.';
      return false;
    } finally {
      _pendingAction = null;
      notifyListeners();
    }
  }

  static String _friendlyAuthError(FirebaseAuthException e) {
    switch (e.code) {
      case 'invalid-credential':
      case 'wrong-password':
      case 'user-not-found':
        return 'Incorrect email or password.';
      case 'email-already-in-use':
        return 'An account with this email already exists. Try signing in instead.';
      case 'weak-password':
        return 'Choose a stronger password (at least 6 characters).';
      case 'invalid-email':
        return 'Enter a valid email address.';
      case 'user-disabled':
        return 'This account has been disabled.';
      case 'too-many-requests':
        return 'Too many attempts. Please wait a moment and try again.';
      case 'operation-not-allowed':
        return 'This sign-in method is not enabled in Firebase Auth.';
      case 'unauthorized-domain':
        return "This domain isn't authorized in Firebase Auth. Add 'localhost' in Authorized domains.";
      default:
        return e.message ?? 'Authentication failed (${e.code}).';
    }
  }

  void _applyFirebaseUser(User? user) {
    _user = user == null
        ? null
        : AuthUser(
            uid: user.uid,
            displayName: user.displayName,
            email: user.email,
            photoUrl: user.photoURL,
          );
  }

  Future<void> _ensureProfileBestEffort(User user) async {
    try {
      await _profiles?.ensureProfile(user);
    } catch (e) {
      debugPrint('Profile bootstrap warning: $e');
    }
  }

  @override
  void dispose() {
    _authSub?.cancel();
    super.dispose();
  }
}
