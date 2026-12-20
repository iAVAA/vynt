import 'package:cloud_firestore/cloud_firestore.dart';

import 'models.dart';
import 'music_models.dart';

/// Listening rooms. Playback state is a tiny document (track, isPlaying,
/// positionMs, stateAt) that every member listens to, so a whole room costs
/// one document read per change: no servers, no Cloud Functions.
class RoomsRepo {
  RoomsRepo([FirebaseFirestore? db]) : _db = db ?? FirebaseFirestore.instance;
  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _rooms => _db.collection('rooms');

  Duration _clockOffset = Duration.zero;
  bool _clockMeasured = false;

  /// Server time as best known on this device.
  DateTime get serverNow => DateTime.now().add(_clockOffset);

  /// Measures the offset between this device's clock and Firestore's by
  /// writing a server timestamp and reading it back (once per session).
  Future<void> syncClock(String uid) async {
    if (_clockMeasured) return;
    final ref = _db.collection('users').doc(uid).collection('private').doc('clock');
    final before = DateTime.now();
    await ref.set({'at': FieldValue.serverTimestamp()});
    final snap = await ref.get(const GetOptions(source: Source.server));
    final after = DateTime.now();
    final server = (snap.data()?['at'] as Timestamp?)?.toDate();
    if (server != null) {
      final midpoint = before.add(after.difference(before) ~/ 2);
      _clockOffset = server.difference(midpoint);
      _clockMeasured = true;
    }
  }

  Stream<Room?> watch(String id) =>
      _rooms.doc(id).snapshots(includeMetadataChanges: false).map((d) => d.exists ? Room.fromDoc(d) : null);

  /// Rooms active in the last two hours, busiest first.
  Stream<List<Room>> live({int limit = 30}) => _rooms
      .where('isPublic', isEqualTo: true)
      .where('lastActive', isGreaterThan: Timestamp.fromDate(DateTime.now().subtract(const Duration(hours: 2))))
      .orderBy('lastActive', descending: true)
      .limit(limit)
      .snapshots()
      .map((s) {
        final rooms = s.docs.map(Room.fromDoc).where((r) => r.memberIds.isNotEmpty).toList();
        rooms.sort((a, b) => b.memberIds.length.compareTo(a.memberIds.length));
        return rooms;
      });

  Future<String> create({
    required AppUser host,
    required String name,
    Track? track,
    bool isPublic = true,
    DjMode djMode = DjMode.host,
  }) async {
    final ref = _rooms.doc();
    await ref.set({
      'name': name.trim().isEmpty ? '${host.displayName}’s room' : name.trim(),
      'hostId': host.uid,
      'hostName': host.displayName,
      'hostPhotoUrl': host.photoUrl,
      'track': track?.toMap(),
      'isPlaying': track != null,
      'positionMs': 0,
      'stateAt': FieldValue.serverTimestamp(),
      'memberIds': [host.uid],
      'queue': <Map<String, dynamic>>[],
      'djMode': djMode.name,
      'isPublic': isPublic,
      'createdAt': FieldValue.serverTimestamp(),
      'lastActive': FieldValue.serverTimestamp(),
    });
    return ref.id;
  }

  Future<void> join(String roomId, String uid) => _rooms.doc(roomId).update({
        'memberIds': FieldValue.arrayUnion([uid]),
        'lastActive': FieldValue.serverTimestamp(),
      });

  Future<void> leave(String roomId, String uid) => _rooms.doc(roomId).update({
        'memberIds': FieldValue.arrayRemove([uid]),
      });

  Future<void> close(String roomId) => _rooms.doc(roomId).delete();

  Future<void> play(String roomId, Track track, {Duration at = Duration.zero, bool? fullTracks}) =>
      _rooms.doc(roomId).update({
        'fullTracks': ?fullTracks,
        'track': track.toMap(),
        'isPlaying': true,
        'positionMs': at.inMilliseconds,
        'stateAt': FieldValue.serverTimestamp(),
        'lastActive': FieldValue.serverTimestamp(),
      });

  Future<void> setPlaying(String roomId, {required bool playing, required Duration position}) =>
      _rooms.doc(roomId).update({
        'isPlaying': playing,
        'positionMs': position.inMilliseconds,
        'stateAt': FieldValue.serverTimestamp(),
        'lastActive': FieldValue.serverTimestamp(),
      });

  Future<void> seek(String roomId, Duration position, bool playing) =>
      setPlaying(roomId, playing: playing, position: position);

  Future<void> enqueue(String roomId, Track track) => _rooms.doc(roomId).update({
        'queue': FieldValue.arrayUnion([track.toMap()]),
        'lastActive': FieldValue.serverTimestamp(),
      });

  /// Moves to the next queued track (or stops when the queue is empty).
  ///
  /// With [ifTrackId]/[ifStateAt] it only advances if the room is still in that
  /// state, so several devices racing to advance skip only one song.
  Future<void> next(String roomId, {String? ifTrackId, DateTime? ifStateAt}) => _db.runTransaction((tx) async {
        final snap = await tx.get(_rooms.doc(roomId));
        if (!snap.exists) return;
        final room = Room.fromDoc(snap);
        if (ifTrackId != null && room.track?.id != ifTrackId) return;
        if (ifStateAt != null && room.stateAt?.millisecondsSinceEpoch != ifStateAt.millisecondsSinceEpoch) return;
        if (room.queue.isEmpty) {
          tx.update(snap.reference, {
            'isPlaying': false,
            'positionMs': 0,
            'stateAt': FieldValue.serverTimestamp(),
          });
          return;
        }
        final rest = room.queue.skip(1).map((t) => t.toMap()).toList();
        tx.update(snap.reference, {
          'track': room.queue.first.toMap(),
          'queue': rest,
          'isPlaying': true,
          'positionMs': 0,
          'stateAt': FieldValue.serverTimestamp(),
          'lastActive': FieldValue.serverTimestamp(),
        });
      });

  Future<void> setDjMode(String roomId, DjMode mode) =>
      _rooms.doc(roomId).update({'djMode': mode.name});

  // ── Room chat & reactions ─────────────────────────────────────────────────

  Stream<List<RoomMessage>> messages(String roomId) => _rooms
      .doc(roomId)
      .collection('messages')
      .orderBy('createdAt', descending: true)
      .limit(60)
      .snapshots()
      .map((s) => s.docs.map(RoomMessage.fromDoc).toList());

  Future<void> say(String roomId, AppUser me, String text, {bool reaction = false}) =>
      _rooms.doc(roomId).collection('messages').add({
        'authorId': me.uid,
        'authorName': me.displayName,
        'text': text,
        'type': reaction ? 'reaction' : 'text',
        'createdAt': FieldValue.serverTimestamp(),
      });
}
