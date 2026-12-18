import 'package:cloud_firestore/cloud_firestore.dart';

import 'models.dart';
import 'music_models.dart';

class PostsPage {
  const PostsPage(this.posts, this.cursor, this.hasMore);
  final List<Post> posts;
  final DocumentSnapshot<Map<String, dynamic>>? cursor;
  final bool hasMore;
}

class PostsRepo {
  PostsRepo([FirebaseFirestore? db]) : _db = db ?? FirebaseFirestore.instance;
  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _posts => _db.collection('posts');

  Future<PostsPage> page({
    DocumentSnapshot<Map<String, dynamic>>? after,
    List<String>? authors,
    int limit = 15,
  }) async {
    Query<Map<String, dynamic>> q = _posts.orderBy('createdAt', descending: true);
    if (authors != null) {
      if (authors.isEmpty) return const PostsPage([], null, false);
      // Firestore `whereIn` takes up to 30 values: the most recent 30 follows.
      q = q.where('authorId', whereIn: authors.take(30).toList());
    }
    if (after != null) q = q.startAfterDocument(after);
    final snap = await q.limit(limit).get();
    return PostsPage(
      snap.docs.map(Post.fromDoc).toList(),
      snap.docs.isEmpty ? after : snap.docs.last,
      snap.docs.length == limit,
    );
  }

  Stream<List<Post>> byAuthor(String uid, {int limit = 30}) => _posts
      .where('authorId', isEqualTo: uid)
      .orderBy('createdAt', descending: true)
      .limit(limit)
      .snapshots()
      .map((s) => s.docs.map(Post.fromDoc).toList());

  Future<Post> create({required String authorId, required String caption, Track? track, String? photoUrl}) async {
    final ref = _posts.doc();
    final data = {
      'authorId': authorId,
      'caption': caption.trim(),
      if (track != null) 'track': track.toMap(),
      // Legacy fields so older app versions still render the post.
      if (track != null) 'trackTitle': track.title,
      if (track != null) 'trackArtist': track.artist,
      if (track?.coverUrl != null) 'coverArtUrl': track!.coverUrl,
      'photoUrl': ?photoUrl,
      'postImageUrl': ?photoUrl,
      'likes': <String>[],
      'commentCount': 0,
      'createdAt': FieldValue.serverTimestamp(),
    };
    await ref.set(data);
    return Post(
      id: ref.id,
      authorId: authorId,
      caption: caption.trim(),
      track: track,
      photoUrl: photoUrl,
      createdAt: DateTime.now(),
    );
  }

  Future<void> delete(String id) => _posts.doc(id).delete();

  Future<void> setLiked(String postId, String uid, bool liked) => _posts.doc(postId).update({
        'likes': liked ? FieldValue.arrayUnion([uid]) : FieldValue.arrayRemove([uid]),
      });

  // ── Comments ──────────────────────────────────────────────────────────────

  Stream<List<Comment>> comments(String postId) => _posts
      .doc(postId)
      .collection('comments')
      .orderBy('createdAt')
      .limitToLast(200)
      .snapshots()
      .map((s) => s.docs.map(Comment.fromDoc).toList());

  Future<void> addComment(String postId, AppUser me, String text) {
    final batch = _db.batch();
    batch.set(_posts.doc(postId).collection('comments').doc(), {
      'authorId': me.uid,
      'authorUsername': me.username,
      'authorProfileImageUrl': me.photoUrl,
      'text': text.trim(),
      'createdAt': FieldValue.serverTimestamp(),
    });
    batch.update(_posts.doc(postId), {'commentCount': FieldValue.increment(1)});
    return batch.commit();
  }

  Future<void> deleteComment(String postId, String commentId) {
    final batch = _db.batch();
    batch.delete(_posts.doc(postId).collection('comments').doc(commentId));
    batch.update(_posts.doc(postId), {'commentCount': FieldValue.increment(-1)});
    return batch.commit();
  }
}
