import 'dart:typed_data';

import 'package:firebase_storage/firebase_storage.dart';

/// Uploads to Firebase Storage paths allowed by storage.rules.
class Uploads {
  Uploads([FirebaseStorage? storage]) : _storage = storage ?? FirebaseStorage.instance;
  final FirebaseStorage _storage;

  Future<String> avatar(String uid, Uint8List bytes) async {
    final ref = _storage.ref('profile_images/$uid.jpg');
    await ref.putData(bytes, SettableMetadata(contentType: 'image/jpeg', cacheControl: 'public,max-age=86400'));
    return ref.getDownloadURL();
  }

  Future<String> postPhoto(String uid, Uint8List bytes) async {
    final ref = _storage.ref('post_images/$uid/${DateTime.now().millisecondsSinceEpoch}.jpg');
    await ref.putData(bytes, SettableMetadata(contentType: 'image/jpeg', cacheControl: 'public,max-age=31536000'));
    return ref.getDownloadURL();
  }
}
