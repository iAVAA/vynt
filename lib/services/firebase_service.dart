import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as path;

class FirebaseService {
  final FirebaseStorage _storage = FirebaseStorage.instance;

  /// Upload image bytes to Firebase Storage (works on Web and Mobile) and return the download URL.
  Future<String?> uploadImageBytes(
    Uint8List bytes,
    String originalName,
    String folder,
  ) async {
    try {
      final safeName = path.basename(originalName);
      final fileName = '${DateTime.now().millisecondsSinceEpoch}_$safeName';
      final ref = _storage.ref().child(folder).child(fileName);

      final uploadTask = ref.putData(
        bytes,
        SettableMetadata(contentType: 'image/jpeg'),
      );
      final snapshot = await uploadTask;
      return await snapshot.ref.getDownloadURL();
    } catch (e) {
      debugPrint('Error uploading image: $e');
      return null;
    }
  }
}
