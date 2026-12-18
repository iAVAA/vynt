import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:path/path.dart' as p;

import 'models.dart';
import 'music_models.dart';

class ChatsRepo {
  ChatsRepo({FirebaseFirestore? db, FirebaseStorage? storage})
      : _db = db ?? FirebaseFirestore.instance,
        _storage = storage ?? FirebaseStorage.instance;

  final FirebaseFirestore _db;
  final FirebaseStorage _storage;

  CollectionReference<Map<String, dynamic>> get _chats => _db.collection('chats');

  Stream<List<ChatThread>> threads(String me) => _chats
      .where('users', arrayContains: me)
      .snapshots()
      .map((s) {
        final list = s.docs.map(ChatThread.fromDoc).toList();
        list.sort((a, b) => (b.updatedAt ?? DateTime.now()).compareTo(a.updatedAt ?? DateTime.now()));
        return list;
      });

  Stream<List<ChatMessage>> messages(String chatId, {int limit = 80}) => _chats
      .doc(chatId)
      .collection('messages')
      .orderBy('createdAt', descending: true)
      .limit(limit)
      .snapshots(includeMetadataChanges: true)
      .map((s) => s.docs.map(ChatMessage.fromDoc).toList());

  Future<String> openWith(String me, String other) async {
    final existing = await _chats.where('users', arrayContains: me).get();
    for (final d in existing.docs) {
      final users = List<String>.from((d.data()['users'] as List?) ?? const []);
      if (users.contains(other)) return d.id;
    }
    final ids = [me, other]..sort();
    final ref = _chats.doc(ids.join('_'));
    await ref.set({
      'users': [me, other],
      'updatedAt': FieldValue.serverTimestamp(),
      'lastMessage': null,
    });
    return ref.id;
  }

  Future<void> markRead(String chatId, String me) =>
      _chats.doc(chatId).update({'readAt.$me': FieldValue.serverTimestamp()});

  Future<void> _send(String chatId, String me, Map<String, dynamic> data, String preview) {
    final now = DateTime.now().millisecondsSinceEpoch;
    final batch = _db.batch();
    batch.set(_chats.doc(chatId).collection('messages').doc(), {
      ...data,
      'authorId': me,
      'createdAt': now,
    });
    batch.update(_chats.doc(chatId), {
      'lastMessage': {'text': preview, 'authorId': me, 'createdAt': now},
      'updatedAt': FieldValue.serverTimestamp(),
      'readAt.$me': FieldValue.serverTimestamp(),
    });
    return batch.commit();
  }

  Future<void> sendText(String chatId, String me, String text) =>
      _send(chatId, me, {'type': 'text', 'text': text.trim()}, text.trim());

  Future<void> sendTrack(String chatId, String me, Track t) => _send(
        chatId,
        me,
        {'type': 'track', 'track': t.toMap(), 'title': t.title, 'artist': t.artist},
        '🎵 ${t.title} · ${t.artist}',
      );

  Future<String> _upload(String chatId, String kind, File file, String contentType) async {
    final name = '${DateTime.now().millisecondsSinceEpoch}_${p.basename(file.path)}';
    final ref = _storage.ref('chats/$chatId/$kind/$name');
    await ref.putFile(file, SettableMetadata(contentType: contentType));
    return ref.getDownloadURL();
  }

  Future<void> sendImage(String chatId, String me, File file) async {
    final ext = p.extension(file.path).replaceAll('.', '').toLowerCase();
    final uri = await _upload(chatId, 'images', file, 'image/${ext == 'jpg' ? 'jpeg' : (ext.isEmpty ? 'jpeg' : ext)}');
    await _send(chatId, me, {
      'type': 'image',
      'uri': uri,
      'name': p.basename(file.path),
      'size': await file.length(),
    }, '📷 Photo');
  }

  Future<void> sendVoice(String chatId, String me, File file, Duration duration) async {
    final uri = await _upload(chatId, 'audio', file, 'audio/mp4');
    await _send(chatId, me, {
      'type': 'audio',
      'uri': uri,
      'name': 'voice.m4a',
      'size': await file.length(),
      'durationMs': duration.inMilliseconds,
    }, '🎙️ Voice message');
  }
}
