import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';

import '../models/user_model.dart';

class AuthProvider extends ChangeNotifier {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  
  UserModel? _currentUserModel;
  UserModel? get currentUserModel => _currentUserModel;

  bool _isLoading = false;
  bool get isLoading => _isLoading;

  AuthProvider() {
    _init();
  }

  void _init() {
    _auth.authStateChanges().listen((User? user) async {
      if (user != null) {
        await _fetchUserData(user.uid);
      } else {
        _currentUserModel = null;
        notifyListeners();
      }
    });
  }

  Future<void> _fetchUserData(String uid) async {
    try {
      final doc = await _firestore.collection('users').doc(uid).get();
      if (doc.exists) {
        _currentUserModel = UserModel.fromMap(doc.data() as Map<String, dynamic>);
      }
      notifyListeners();
    } catch (e) {
      debugPrint("Error fetching user data: $e");
    }
  }

  void setLoading(bool val) {
    _isLoading = val;
    notifyListeners();
  }

  Future<bool> signInWithEmail(String email, String password) async {
    setLoading(true);
    try {
      await _auth.signInWithEmailAndPassword(email: email, password: password);
      setLoading(false);
      return true;
    } catch (e) {
      debugPrint('Error signing in with Email: $e');
      setLoading(false);
      return false;
    }
  }

  Future<bool> registerWithEmail(String email, String password, String username, String name) async {
    setLoading(true);
    try {
      UserCredential cred = await _auth.createUserWithEmailAndPassword(email: email, password: password);
      if (cred.user != null) {
        UserModel newUser = UserModel(
          uid: cred.user!.uid,
          email: email,
          name: name,
          username: username,
          createdAt: DateTime.now(),
        );
        await _firestore.collection('users').doc(cred.user!.uid).set(newUser.toMap());
      }
      setLoading(false);
      return true;
    } catch (e) {
      debugPrint('Error registering with Email: $e');
      setLoading(false);
      return false;
    }
  }

  static bool _googleInitialized = false;

  /// Runs the Google sign-in flow and returns a Firebase credential, or null
  /// if the user cancelled.
  static Future<OAuthCredential?> googleCredential() async {
    final google = GoogleSignIn.instance;
    if (!_googleInitialized) {
      final serverClientId = dotenv.env['GOOGLE_SERVER_CLIENT_ID'];
      await google.initialize(
        serverClientId:
            (serverClientId?.isNotEmpty ?? false) ? serverClientId : null,
      );
      _googleInitialized = true;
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

  Future<bool> signInWithGoogle() async {
    setLoading(true);
    try {
      final credential = await googleCredential();
      if (credential == null) {
        setLoading(false);
        return false;
      }

      UserCredential userCredential = await _auth.signInWithCredential(credential);
      await _saveSocialUserData(userCredential.user);
      setLoading(false);
      return true;
    } catch (e) {
      debugPrint('Error signing in with Google: $e');
      setLoading(false);
      return false;
    }
  }

  String _sha256ofString(String input) {
    final bytes = utf8.encode(input);
    final digest = sha256.convert(bytes);
    return digest.toString();
  }

  Future<bool> signInWithApple() async {
    setLoading(true);
    try {
      final rawNonce = generateNonce();
      final nonce = _sha256ofString(rawNonce);

      final appleCredential = await SignInWithApple.getAppleIDCredential(
        scopes: [
          AppleIDAuthorizationScopes.email,
          AppleIDAuthorizationScopes.fullName,
        ],
        nonce: nonce,
      );

      final credential = OAuthProvider("apple.com").credential(
        idToken: appleCredential.identityToken,
        rawNonce: rawNonce,
      );

      UserCredential userCredential = await _auth.signInWithCredential(credential);
      await _saveSocialUserData(userCredential.user);
      setLoading(false);
      return true;
    } catch (e) {
      debugPrint('Error signing in with Apple: $e');
      setLoading(false);
      return false;
    }
  }

  Future<void> _saveSocialUserData(User? user) async {
    if (user == null) return;
    
    final doc = await _firestore.collection('users').doc(user.uid).get();
    if (!doc.exists) {
      // Create new user entry
      UserModel newUser = UserModel(
        uid: user.uid,
        email: user.email ?? '',
        name: user.displayName ?? 'User',
        username: 'user_${user.uid.substring(0, 5)}',
        profileImageUrl: user.photoURL,
        createdAt: DateTime.now(),
      );
      await _firestore.collection('users').doc(user.uid).set(newUser.toMap());
    }
  }

  Future<bool> isUsernameAvailable(String username) async {
    try {
      final query = await _firestore
          .collection('users')
          .where('username', isEqualTo: username.trim().toLowerCase())
          .limit(1)
          .get();
      return query.docs.isEmpty;
    } catch (e) {
      debugPrint('Error checking username availability: $e');
      return false;
    }
  }

  Future<void> setupProfile(String uid, String username, String name) async {
    try {
      await _firestore.collection('users').doc(uid).set(
        {
          'username': username.trim().toLowerCase(),
          'name': name.trim(),
        },
        SetOptions(merge: true),
      );
      await _fetchUserData(uid);
    } catch (e) {
      debugPrint('Error setting up profile: $e');
    }
  }

  Future<bool> updateProfile({
    String? name,
    String? username,
    String? bio,
    String? profileImageUrl,
  }) async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return false;
    try {
      final Map<String, dynamic> data = {};
      if (name != null) data['name'] = name.trim();
      if (username != null) data['username'] = username.trim().toLowerCase();
      if (bio != null) data['bio'] = bio.trim();
      if (profileImageUrl != null) data['profileImageUrl'] = profileImageUrl;
      if (data.isEmpty) return true;
      await _firestore
          .collection('users')
          .doc(uid)
          .set(data, SetOptions(merge: true));
      await _fetchUserData(uid);
      return true;
    } catch (e) {
      debugPrint('Error updating profile: $e');
      return false;
    }
  }

  Future<void> signOut() async {
    await _auth.signOut();
  }
}