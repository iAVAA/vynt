import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_chat_types/flutter_chat_types.dart' as types;
import 'package:vynt/models/track_catalog.dart';

class ChatProvider extends ChangeNotifier {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseStorage _storage = FirebaseStorage.instance;

  String? get currentUserId => _auth.currentUser?.uid;

  // ---------------------------------------------------------------------------
  // Users
  // ---------------------------------------------------------------------------

  Stream<List<Map<String, dynamic>>> getUsersStream() {
    if (currentUserId == null) return const Stream.empty();

    return _firestore.collection('users').limit(50).snapshots().map((snapshot) {
      return snapshot.docs
          .where((doc) => doc.id != currentUserId)
          .map((doc) => doc.data())
          .toList();
    });
  }

  // ---------------------------------------------------------------------------
  // Chats list
  // ---------------------------------------------------------------------------

  Stream<List<Map<String, dynamic>>> getChatsStream() {
    if (currentUserId == null) return const Stream.empty();

    return _firestore
        .collection('chats')
        .where('users', arrayContains: currentUserId)
        // Removed orderBy to avoid requiring a composite index in Firestore.
        // Sorting is done in Dart instead.
        .snapshots()
        .map((snapshot) {
      final chats = snapshot.docs.map((doc) {
        final data = doc.data();
        data['id'] = doc.id;
        return data;
      }).toList();

      // Sort descending by updatedAt
      chats.sort((a, b) {
        final t1 = a['updatedAt'] as Timestamp?;
        final t2 = b['updatedAt'] as Timestamp?;
        // Local pending writes might have null updatedAt; treat them as most recent
        if (t1 == null && t2 == null) return 0;
        if (t1 == null) return -1;
        if (t2 == null) return 1;
        return t2.compareTo(t1);
      });

      return chats;
    });
  }

  // ---------------------------------------------------------------------------
  // Messages stream — handles text, audio, image, file types
  // ---------------------------------------------------------------------------

  Stream<List<types.Message>> getMessagesStream(String chatId) {
    return _firestore
        .collection('chats')
        .doc(chatId)
        .collection('messages')
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs.map((doc) {
        return _docToMessage(doc.id, doc.data());
      }).toList();
    });
  }

  types.Message _docToMessage(String id, Map<String, dynamic> data) {
    final author = types.User(id: data['authorId'] as String? ?? '');
    final createdAt =
        data['createdAt'] as int? ?? DateTime.now().millisecondsSinceEpoch;
    final type = data['type'] as String? ?? 'text';

    switch (type) {
      case 'audio':
        return types.AudioMessage(
          id: id,
          author: author,
          createdAt: createdAt,
          name: data['name'] as String? ?? 'voice_message.m4a',
          size: data['size'] as int? ?? 0,
          uri: data['uri'] as String? ?? '',
          duration:
              Duration(milliseconds: data['durationMs'] as int? ?? 0),
        );

      case 'image':
        return types.ImageMessage(
          id: id,
          author: author,
          createdAt: createdAt,
          name: data['name'] as String? ?? 'image.jpg',
          size: data['size'] as int? ?? 0,
          uri: data['uri'] as String? ?? '',
          height: (data['height'] as num?)?.toDouble(),
          width: (data['width'] as num?)?.toDouble(),
        );

      case 'file':
        return types.FileMessage(
          id: id,
          author: author,
          createdAt: createdAt,
          name: data['name'] as String? ?? 'file',
          size: data['size'] as int? ?? 0,
          uri: data['uri'] as String? ?? '',
          mimeType: data['mimeType'] as String?,
        );

      case 'track':
        return types.CustomMessage(
          id: id,
          author: author,
          createdAt: createdAt,
          metadata: {
            'type': 'track',
            'title': data['title'] as String? ?? 'Unknown Track',
            'artist': data['artist'] as String? ?? 'Unknown Artist',
            'coverAsset': data['coverAsset'] as String? ??
                'assets/test_pictures/cover_art/1.jpeg',
            'duration': data['duration'] as String? ?? '3:00',
          },
        );

      default: // 'text'
        return types.TextMessage(
          id: id,
          author: author,
          createdAt: createdAt,
          text: data['text'] as String? ?? '',
        );
    }
  }

  // ---------------------------------------------------------------------------
  // Send text
  // ---------------------------------------------------------------------------

  Future<void> sendMessage(String chatId, String text) async {
    if (currentUserId == null) return;

    final createdAt = DateTime.now().millisecondsSinceEpoch;
    final messageData = {
      'authorId': currentUserId,
      'createdAt': createdAt,
      'text': text,
      'type': 'text',
    };

    await _firestore
        .collection('chats')
        .doc(chatId)
        .collection('messages')
        .add(messageData);

    await _firestore.collection('chats').doc(chatId).update({
      'lastMessage': {'text': text, 'createdAt': createdAt},
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  // ---------------------------------------------------------------------------
  // Send audio
  // ---------------------------------------------------------------------------

  Future<void> sendAudioMessage(
      String chatId, String localPath, int durationMs) async {
    if (currentUserId == null) return;

    final file = File(localPath);
    final size = await file.length();
    final fileName =
        'voice_${currentUserId}_${DateTime.now().millisecondsSinceEpoch}.m4a';

    final ref = _storage.ref().child('chats/$chatId/audio/$fileName');
    await ref.putFile(file,
        SettableMetadata(contentType: 'audio/mp4'));
    final uri = await ref.getDownloadURL();

    final createdAt = DateTime.now().millisecondsSinceEpoch;
    final messageData = {
      'authorId': currentUserId,
      'createdAt': createdAt,
      'type': 'audio',
      'name': fileName,
      'size': size,
      'uri': uri,
      'durationMs': durationMs,
    };

    await _firestore
        .collection('chats')
        .doc(chatId)
        .collection('messages')
        .add(messageData);

    await _firestore.collection('chats').doc(chatId).update({
      'lastMessage': {'text': '🎤 Voice message', 'createdAt': createdAt},
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  // ---------------------------------------------------------------------------
  // Send image
  // ---------------------------------------------------------------------------

  Future<void> sendImageMessage(String chatId, String localPath) async {
    if (currentUserId == null) return;

    final file = File(localPath);
    final size = await file.length();
    final ext = localPath.split('.').last.toLowerCase();
    final fileName =
        'img_${currentUserId}_${DateTime.now().millisecondsSinceEpoch}.$ext';

    final ref = _storage.ref().child('chats/$chatId/images/$fileName');
    await ref.putFile(file, SettableMetadata(contentType: 'image/$ext'));
    final uri = await ref.getDownloadURL();

    final createdAt = DateTime.now().millisecondsSinceEpoch;
    final messageData = {
      'authorId': currentUserId,
      'createdAt': createdAt,
      'type': 'image',
      'name': fileName,
      'size': size,
      'uri': uri,
    };

    await _firestore
        .collection('chats')
        .doc(chatId)
        .collection('messages')
        .add(messageData);

    await _firestore.collection('chats').doc(chatId).update({
      'lastMessage': {'text': '📷 Photo', 'createdAt': createdAt},
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  // ---------------------------------------------------------------------------
  // Send file
  // ---------------------------------------------------------------------------

  Future<void> sendFileMessage(
      String chatId, String localPath, String name, String? mimeType) async {
    if (currentUserId == null) return;

    final file = File(localPath);
    final size = await file.length();
    final fileName =
        'file_${currentUserId}_${DateTime.now().millisecondsSinceEpoch}_$name';

    final ref = _storage.ref().child('chats/$chatId/files/$fileName');
    await ref.putFile(
        file, SettableMetadata(contentType: mimeType ?? 'application/octet-stream'));
    final uri = await ref.getDownloadURL();

    final createdAt = DateTime.now().millisecondsSinceEpoch;
    final messageData = {
      'authorId': currentUserId,
      'createdAt': createdAt,
      'type': 'file',
      'name': name,
      'size': size,
      'uri': uri,
      'mimeType': mimeType,
    };

    await _firestore
        .collection('chats')
        .doc(chatId)
        .collection('messages')
        .add(messageData);

    await _firestore.collection('chats').doc(chatId).update({
      'lastMessage': {'text': '📎 $name', 'createdAt': createdAt},
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  // ---------------------------------------------------------------------------
  // Send track / song
  // ---------------------------------------------------------------------------

  Future<void> sendTrackMessage(String chatId, TrackItem track) async {
    if (currentUserId == null) return;

    final createdAt = DateTime.now().millisecondsSinceEpoch;
    final messageData = {
      'authorId': currentUserId,
      'createdAt': createdAt,
      'type': 'track',
      'title': track.title,
      'artist': track.artist,
      'coverAsset': track.coverAsset,
      'duration': track.duration,
    };

    await _firestore
        .collection('chats')
        .doc(chatId)
        .collection('messages')
        .add(messageData);

    await _firestore.collection('chats').doc(chatId).update({
      'lastMessage': {
        'text': '🎵 ${track.title} · ${track.artist}',
        'createdAt': createdAt,
      },
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  // ---------------------------------------------------------------------------
  // Get or create chat room
  // ---------------------------------------------------------------------------

  Future<String> getOrCreateChat(String otherUserId) async {
    if (currentUserId == null) throw Exception('User not logged in');

    final querySnapshot = await _firestore
        .collection('chats')
        .where('users', arrayContains: currentUserId)
        .get();

    for (var doc in querySnapshot.docs) {
      final List<dynamic> users = doc.data()['users'] ?? [];
      if (users.contains(otherUserId)) return doc.id;
    }

    final newChatRef = await _firestore.collection('chats').add({
      'users': [currentUserId, otherUserId],
      'updatedAt': FieldValue.serverTimestamp(),
      'lastMessage': null,
    });

    return newChatRef.id;
  }
}
