import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';

import '../data/models.dart';
import '../data/users_repo.dart';

enum SessionStatus { loading, signedOut, needsProfile, ready }

/// Who is signed in, and their live profile.
class Session extends ChangeNotifier {
  Session({required this.users, FirebaseAuth? auth}) : _auth = auth ?? FirebaseAuth.instance {
    _authSub = _auth.authStateChanges().listen(_onAuth);
  }

  final UsersRepo users;
  final FirebaseAuth _auth;
  StreamSubscription<User?>? _authSub;
  StreamSubscription<AppUser?>? _profileSub;

  SessionStatus _status = SessionStatus.loading;
  AppUser? _me;
  bool _busy = false;

  SessionStatus get status => _status;
  AppUser? get me => _me;
  String? get uid => _auth.currentUser?.uid;
  User? get firebaseUser => _auth.currentUser;
  bool get busy => _busy;

  void _onAuth(User? user) {
    _profileSub?.cancel();
    if (user == null) {
      _me = null;
      _status = SessionStatus.signedOut;
      notifyListeners();
      return;
    }
    _status = SessionStatus.loading;
    notifyListeners();
    _profileSub = users.watch(user.uid).listen((profile) {
      _me = profile;
      _status = (profile == null || profile.needsSetup)
          ? SessionStatus.needsProfile
          : SessionStatus.ready;
      notifyListeners();
    }, onError: (Object e) {
      debugPrint('Profile stream error: $e');
      _status = SessionStatus.needsProfile;
      notifyListeners();
    });
  }

  Future<T> _run<T>(Future<T> Function() body) async {
    _busy = true;
    notifyListeners();
    try {
      return await body();
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  // ── Email ─────────────────────────────────────────────────────────────────

  Future<String?> signInWithEmail(String email, String password) => _run(() async {
        try {
          await _auth.signInWithEmailAndPassword(email: email.trim(), password: password);
          return null;
        } on FirebaseAuthException catch (e) {
          return authErrorText(e);
        }
      });

  Future<String?> signUpWithEmail(String email, String password) => _run(() async {
        try {
          await _auth.createUserWithEmailAndPassword(email: email.trim(), password: password);
          return null;
        } on FirebaseAuthException catch (e) {
          return authErrorText(e);
        }
      });

  Future<String?> resetPassword(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email.trim());
      return null;
    } on FirebaseAuthException catch (e) {
      return authErrorText(e);
    }
  }

  // ── Google & Apple ────────────────────────────────────────────────────────

  static bool _googleReady = false;

  static Future<AuthCredential?> googleCredential() async {
    final google = GoogleSignIn.instance;
    if (!_googleReady) {
      final serverClientId = dotenv.maybeGet('GOOGLE_SERVER_CLIENT_ID');
      await google.initialize(
        serverClientId: (serverClientId?.isNotEmpty ?? false) ? serverClientId : null,
      );
      _googleReady = true;
    }
    try {
      final account = await google.authenticate();
      final idToken = account.authentication.idToken;
      if (idToken == null) return null;
      return GoogleAuthProvider.credential(idToken: idToken);
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) return null;
      rethrow;
    }
  }

  static String _sha256(String input) => sha256.convert(utf8.encode(input)).toString();

  static Future<AuthCredential?> appleCredential() async {
    final rawNonce = generateNonce();
    final apple = await SignInWithApple.getAppleIDCredential(
      scopes: [AppleIDAuthorizationScopes.email, AppleIDAuthorizationScopes.fullName],
      nonce: _sha256(rawNonce),
    );
    return OAuthProvider('apple.com').credential(
      idToken: apple.identityToken,
      rawNonce: rawNonce,
    );
  }

  Future<String?> signInWithGoogle() => _social(googleCredential);
  Future<String?> signInWithApple() => _social(appleCredential);

  Future<String?> _social(Future<AuthCredential?> Function() getCredential) => _run(() async {
        try {
          final cred = await getCredential();
          if (cred == null) return null; // cancelled
          final result = await _auth.signInWithCredential(cred);
          final user = result.user;
          if (user != null && result.additionalUserInfo?.isNewUser == true) {
            await users.create(
              uid: user.uid,
              username: '',
              name: user.displayName ?? '',
              photoUrl: user.photoURL,
            );
          }
          return null;
        } on SignInWithAppleAuthorizationException catch (e) {
          if (e.code == AuthorizationErrorCode.canceled) return null;
          return 'Apple sign-in didn’t finish. Try again.';
        } on FirebaseAuthException catch (e) {
          return authErrorText(e);
        } catch (e) {
          debugPrint('Social sign-in failed: $e');
          return 'Sign-in didn’t finish. Try again.';
        }
      });

  // ── Profile ───────────────────────────────────────────────────────────────

  Future<String?> completeProfile({required String username, required String name}) => _run(() async {
        final u = _auth.currentUser;
        if (u == null) return 'You’re signed out.';
        final clean = username.trim().toLowerCase();
        if (!await users.isUsernameAvailable(clean, exceptUid: u.uid)) {
          return '@$clean is taken. Try another.';
        }
        await users.create(uid: u.uid, username: clean, name: name, photoUrl: _me?.photoUrl ?? u.photoURL);
        return null;
      });

  Future<void> signOut() async {
    try {
      // Never let Google (which may not be initialized) block signing out.
      await GoogleSignIn.instance.signOut().timeout(const Duration(seconds: 3));
    } catch (_) {}
    await _auth.signOut();
  }

  /// Deletes the Firebase account. Firebase may require a recent sign-in;
  /// in that case the caller asks the user to sign in again.
  Future<String?> deleteAccount() async {
    final user = _auth.currentUser;
    if (user == null) return null;
    // Firebase only deletes accounts signed in during the last few minutes.
    // Check first, so we never wipe the data and then fail to remove the login.
    final last = user.metadata.lastSignInTime;
    if (last == null || DateTime.now().difference(last) > const Duration(minutes: 4)) {
      return 'For your security, sign out and back in, then delete your account.';
    }
    try {
      await users.deleteAllData(user.uid);
    } catch (e) {
      debugPrint('Deleting account data failed: $e');
      return 'Couldn’t delete your data. Check your connection and try again.';
    }
    try {
      await user.delete();
      return null;
    } on FirebaseAuthException catch (e) {
      if (e.code == 'requires-recent-login') {
        return 'For your security, sign out and back in, then delete your account.';
      }
      return authErrorText(e);
    }
  }

  @override
  void dispose() {
    _authSub?.cancel();
    _profileSub?.cancel();
    super.dispose();
  }
}

String authErrorText(FirebaseAuthException e) => switch (e.code) {
      'invalid-email' => 'That email address doesn’t look right.',
      'user-disabled' => 'This account has been disabled.',
      'user-not-found' || 'wrong-password' || 'invalid-credential' =>
        'Email or password is incorrect.',
      'email-already-in-use' => 'An account already uses this email. Sign in instead.',
      'weak-password' => 'Use at least 8 characters for your password.',
      'too-many-requests' => 'Too many attempts. Wait a minute and try again.',
      'network-request-failed' => 'You’re offline. Check your connection.',
      'account-exists-with-different-credential' =>
        'This email is linked to another sign-in method. Use that one.',
      _ => e.message ?? 'Something went wrong. Try again.',
    };
