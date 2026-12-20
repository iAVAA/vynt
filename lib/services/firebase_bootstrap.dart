import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';

import '../firebase_options.dart';

/// Run with `--dart-define=USE_EMULATORS=true` to talk to the local Firebase
/// emulators (auth, firestore, storage) instead of the production project.
/// Nothing touches the real backend in that mode, so it's free and safe.
const bool kUseFirebaseEmulators = bool.fromEnvironment('USE_EMULATORS');
const String _emulatorHost =
    String.fromEnvironment('EMULATOR_HOST', defaultValue: 'localhost');

Future<void> initFirebase() async {
  if (Firebase.apps.isNotEmpty) return;

  if (kUseFirebaseEmulators) {
    await Firebase.initializeApp(
      options: const FirebaseOptions(
        apiKey: 'demo-key',
        appId: '1:000000000000:web:0000000000000000',
        messagingSenderId: '000000000000',
        projectId: 'demo-vynt',
        storageBucket: 'demo-vynt.appspot.com',
      ),
    );
    await FirebaseAuth.instance.useAuthEmulator(_emulatorHost, 9099);
    FirebaseFirestore.instance.useFirestoreEmulator(_emulatorHost, 8080);
    await FirebaseStorage.instance.useStorageEmulator(_emulatorHost, 9199);
    debugPrint('Vynt: using Firebase emulators on $_emulatorHost');
    // Optional auto-login for previews: --dart-define=DEMO_EMAIL=... 
    const demoEmail = String.fromEnvironment('DEMO_EMAIL');
    if (demoEmail.isNotEmpty && FirebaseAuth.instance.currentUser == null) {
      await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: demoEmail,
        password: const String.fromEnvironment('DEMO_PASSWORD',
            defaultValue: 'password123'),
      );
    }
    return;
  }

  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  // Offline cache keeps the app snappy and saves reads on reopen.
  FirebaseFirestore.instance.settings = const Settings(
    persistenceEnabled: true,
    cacheSizeBytes: 100 * 1024 * 1024,
  );
}
