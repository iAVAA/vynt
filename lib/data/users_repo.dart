import 'package:cloud_firestore/cloud_firestore.dart';

import 'models.dart';
import 'music_models.dart';

/// Profiles, follows, saved music and "now playing" presence.
class UsersRepo {
  UsersRepo([FirebaseFirestore? db]) : _db = db ?? FirebaseFirestore.instance;
  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _users => _db.collection('users');

  final Map<String, AppUser> _cache = {};
  AppUser? cached(String uid) => _cache[uid];

  Stream<AppUser?> watch(String uid) => _users.doc(uid).snapshots().map((d) {
        if (!d.exists) return null;
        final u = AppUser.fromDoc(d);
        _cache[uid] = u;
        return u;
      });

  /// Live profiles for up to 30 users (used for "listening now").
  Stream<List<AppUser>> watchMany(List<String> ids) {
    final list = ids.where((i) => i.isNotEmpty).take(30).toList();
    if (list.isEmpty) return Stream.value(const []);
    return _users.where(FieldPath.documentId, whereIn: list).snapshots().map(
          (s) => s.docs.map((d) => _cache[d.id] = AppUser.fromDoc(d)).toList(),
        );
  }

  Future<AppUser?> get(String uid) async {
    final hit = _cache[uid];
    if (hit != null) return hit;
    final d = await _users.doc(uid).get();
    if (!d.exists) return null;
    return _cache[uid] = AppUser.fromDoc(d);
  }

  /// Loads many profiles with as few reads as possible (`whereIn` takes 30).
  Future<Map<String, AppUser>> getMany(Iterable<String> ids) async {
    final missing = ids.where((id) => id.isNotEmpty && !_cache.containsKey(id)).toSet().toList();
    for (var i = 0; i < missing.length; i += 30) {
      final chunk = missing.sublist(i, i + 30 > missing.length ? missing.length : i + 30);
      final snap = await _users.where(FieldPath.documentId, whereIn: chunk).get();
      for (final d in snap.docs) {
        _cache[d.id] = AppUser.fromDoc(d);
      }
    }
    return {for (final id in ids) if (_cache[id] != null) id: _cache[id]!};
  }

  Future<void> create({required String uid, required String username, required String name, String? photoUrl}) =>
      _users.doc(uid).set({
        'uid': uid,
        'username': username.trim().toLowerCase(),
        'name': name.trim(),
        'photoUrl': photoUrl,
        'createdAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

  Future<void> update(String uid, {String? username, String? name, String? bio, String? photoUrl, Track? favoriteTrack}) {
    final data = <String, dynamic>{'uid': uid};
    if (username != null) data['username'] = username.trim().toLowerCase();
    if (name != null) data['name'] = name.trim();
    if (bio != null) data['bio'] = bio.trim();
    if (photoUrl != null) {
      data['photoUrl'] = photoUrl;
      data['profileImageUrl'] = photoUrl; // older app versions read this
    }
    if (favoriteTrack != null) data['favoriteTrack'] = favoriteTrack.toMap();
    _cache.remove(uid);
    return _users.doc(uid).set(data, SetOptions(merge: true));
  }

  Future<bool> isUsernameAvailable(String username, {String? exceptUid}) async {
    final q = await _users.where('username', isEqualTo: username.trim().toLowerCase()).limit(2).get();
    return q.docs.every((d) => d.id == exceptUid);
  }

  /// Prefix search on usernames (case-insensitive because usernames are
  /// stored lowercase).
  Future<List<AppUser>> search(String query, {int limit = 20}) async {
    final q = query.trim().toLowerCase().replaceAll('@', '');
    if (q.isEmpty) return const [];
    final snap = await _users
        .orderBy('username')
        .startAt([q])
        .endAt(['$q\uf8ff'])
        .limit(limit)
        .get();
    return snap.docs.map((d) => _cache[d.id] = AppUser.fromDoc(d)).toList();
  }

  Future<List<AppUser>> newest({int limit = 20}) async {
    final snap = await _users.orderBy('createdAt', descending: true).limit(limit).get();
    return snap.docs.map((d) => _cache[d.id] = AppUser.fromDoc(d)).toList();
  }

  // ── Follows ──────────────────────────────────────────────────────────────
  // users/{a}/following/{b} and users/{b}/followers/{a} are written together.

  Stream<bool> isFollowing(String me, String other) =>
      _users.doc(me).collection('following').doc(other).snapshots().map((d) => d.exists);

  Future<void> follow(String me, String other) {
    final batch = _db.batch();
    final at = FieldValue.serverTimestamp();
    batch.set(_users.doc(me).collection('following').doc(other), {'at': at});
    batch.set(_users.doc(other).collection('followers').doc(me), {'at': at});
    return batch.commit();
  }

  Future<void> unfollow(String me, String other) {
    final batch = _db.batch();
    batch.delete(_users.doc(me).collection('following').doc(other));
    batch.delete(_users.doc(other).collection('followers').doc(me));
    return batch.commit();
  }

  Stream<List<String>> followingIds(String uid) => _users
      .doc(uid)
      .collection('following')
      .snapshots()
      .map((s) => s.docs.map((d) => d.id).toList());

  Future<List<String>> followerIds(String uid) async =>
      (await _users.doc(uid).collection('followers').get()).docs.map((d) => d.id).toList();

  /// Counts use aggregation queries: one read per 1000 docs.
  Future<({int followers, int following})> followCounts(String uid) async {
    final results = await Future.wait([
      _users.doc(uid).collection('followers').count().get(),
      _users.doc(uid).collection('following').count().get(),
    ]);
    return (followers: results[0].count ?? 0, following: results[1].count ?? 0);
  }

  // ── Account deletion ────────────────────────────────────────────────────

  /// Removes the profile and everything this user created that the rules let
  /// them delete: posts, follows, saved music and private docs.
  Future<void> deleteAllData(String uid) async {
    Future<void> deleteAll(Query<Map<String, dynamic>> q) async {
      while (true) {
        final snap = await q.limit(200).get();
        if (snap.docs.isEmpty) return;
        final batch = _db.batch();
        for (final d in snap.docs) {
          batch.delete(d.reference);
        }
        await batch.commit();
        if (snap.docs.length < 200) return;
      }
    }

    await deleteAll(_db.collection('posts').where('authorId', isEqualTo: uid));
    final following = await _users.doc(uid).collection('following').get();
    for (final d in following.docs) {
      await unfollow(uid, d.id);
    }
    await deleteAll(_users.doc(uid).collection('saved'));
    await deleteAll(_users.doc(uid).collection('private'));
    await _users.doc(uid).delete();
    _cache.remove(uid);
  }

  // ── Now playing ───────────────────────────────────────────────────────────

  Future<void> setNowPlaying(String uid, Track? track, {String? roomId}) =>
      _users.doc(uid).set({
        'nowPlaying': track == null
            ? null
            : {
                'track': track.toMap(),
                'at': FieldValue.serverTimestamp(),
                'roomId': ?roomId,
              },
        // mergeFields replaces the whole map; plain merge would keep a stale
        // roomId from an earlier room inside it.
      }, SetOptions(mergeFields: ['nowPlaying']));

  // ── Saved music (library) ─────────────────────────────────────────────────

  CollectionReference<Map<String, dynamic>> _saved(String uid) =>
      _users.doc(uid).collection('saved');

  Stream<List<SavedItem>> savedItems(String uid) => _saved(uid)
      .orderBy('at', descending: true)
      .limit(200)
      .snapshots()
      .map((s) => s.docs.map(SavedItem.fromDoc).whereType<SavedItem>().toList());

  Future<void> saveTrack(String uid, Track t) => _saved(uid).doc('t_${t.id}').set({
        'kind': 'track',
        'track': t.toMap(),
        'at': FieldValue.serverTimestamp(),
      });

  Future<void> saveAlbum(String uid, Album a) => _saved(uid).doc('a_${a.id}').set({
        'kind': 'album',
        'album': a.toMap(),
        'at': FieldValue.serverTimestamp(),
      });

  Future<void> unsave(String uid, String savedId) => _saved(uid).doc(savedId).delete();
}

class SavedItem {
  const SavedItem({required this.id, this.track, this.album});
  final String id;
  final Track? track;
  final Album? album;

  static SavedItem? fromDoc(DocumentSnapshot<Map<String, dynamic>> d) {
    final data = d.data() ?? const {};
    if (data['kind'] == 'track') {
      final t = Track.fromMap(data['track']);
      return t == null ? null : SavedItem(id: d.id, track: t);
    }
    final a = Album.fromMap(data['album']);
    return a == null ? null : SavedItem(id: d.id, album: a);
  }

  static String trackKey(Track t) => 't_${t.id}';
  static String albumKey(Album a) => 'a_${a.id}';
}
