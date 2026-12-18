import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import '../models/comment_model.dart';
import '../models/post_model.dart';
import '../widgets/common/safe_network_image.dart';

class PostProvider extends ChangeNotifier {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  List<PostModel> _posts = [];
  List<PostModel> get posts => _posts;

  bool _isLoading = false;
  bool get isLoading => _isLoading;

  PostProvider() {
    // Listen to auth state: fetch posts only when user is authenticated
    _auth.authStateChanges().listen((user) {
      if (user != null) {
        fetchPosts();
      } else {
        _posts = [];
        _authorCache.clear();
        _lastDoc = null;
        _hasMore = true;
        notifyListeners();
      }
    });
  }

  static const int _pageSize = 20;
  DocumentSnapshot<Map<String, dynamic>>? _lastDoc;
  bool _hasMore = true;
  bool get hasMore => _hasMore;
  bool _isLoadingMore = false;
  bool get isLoadingMore => _isLoadingMore;

  /// Cache of author profiles so the feed doesn't re-read the same user doc
  /// for every post (saves Firestore reads).
  final Map<String, Map<String, dynamic>> _authorCache = {};

  Future<void> fetchPosts() async {
    _isLoading = true;
    notifyListeners();

    try {
      final snapshot = await _firestore
          .collection('posts')
          .orderBy('createdAt', descending: true)
          .limit(_pageSize)
          .get();
      _lastDoc = snapshot.docs.isNotEmpty ? snapshot.docs.last : null;
      _hasMore = snapshot.docs.length == _pageSize;
      _posts = await _hydrate(snapshot.docs);
    } catch (e) {
      debugPrint('Error fetching posts: $e');
    }

    _isLoading = false;
    notifyListeners();
  }

  /// Loads the next page of the feed (infinite scroll).
  Future<void> loadMorePosts() async {
    if (_isLoadingMore || !_hasMore || _lastDoc == null) return;
    _isLoadingMore = true;
    notifyListeners();
    try {
      final snapshot = await _firestore
          .collection('posts')
          .orderBy('createdAt', descending: true)
          .startAfterDocument(_lastDoc!)
          .limit(_pageSize)
          .get();
      if (snapshot.docs.isNotEmpty) _lastDoc = snapshot.docs.last;
      _hasMore = snapshot.docs.length == _pageSize;
      _posts = [..._posts, ...await _hydrate(snapshot.docs)];
    } catch (e) {
      debugPrint('Error loading more posts: $e');
    }
    _isLoadingMore = false;
    notifyListeners();
  }

  Future<List<PostModel>> _hydrate(
      List<QueryDocumentSnapshot<Map<String, dynamic>>> docs) async {
    final posts = docs.map((d) => PostModel.fromMap(d.data(), d.id)).toList();
    await _loadAuthors(posts.map((p) => p.authorId));
    for (final post in posts) {
      final author = _authorCache[post.authorId];
      if (author != null) {
        post.authorUsername = author['username'] as String?;
        post.authorProfileImageUrl =
            sanitizeImageUrl(author['profileImageUrl'] as String?);
      }
    }
    return posts;
  }

  /// Fetches missing author docs in batches of 30 (Firestore `whereIn` limit).
  Future<void> _loadAuthors(Iterable<String> ids) async {
    final missing = ids
        .where((id) => id.isNotEmpty && !_authorCache.containsKey(id))
        .toSet()
        .toList();
    for (var i = 0; i < missing.length; i += 30) {
      final chunk = missing.sublist(i, (i + 30).clamp(0, missing.length));
      final snap = await _firestore
          .collection('users')
          .where(FieldPath.documentId, whereIn: chunk)
          .get();
      for (final d in snap.docs) {
        _authorCache[d.id] = d.data();
      }
    }
  }

  PostModel? getPost(String id) {
    try {
      return _posts.firstWhere((p) => p.id == id);
    } catch (e) {
      return null;
    }
  }

  bool isPostLiked(String id) {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return false;
    final post = getPost(id);
    if (post == null) return false;
    return post.isLikedBy(uid);
  }

  int getPostLikeCount(String id) {
    final post = getPost(id);
    return post?.likeCount ?? 0;
  }

  Future<void> toggleLike(String id) async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return;
    
    final postIndex = _posts.indexWhere((p) => p.id == id);
    if (postIndex == -1) return;
    
    final post = _posts[postIndex];
    final isCurrentlyLiked = post.isLikedBy(uid);

    // Optimistic update
    if (isCurrentlyLiked) {
      post.likes.remove(uid);
    } else {
      post.likes.add(uid);
    }
    notifyListeners();

    try {
      final postRef = _firestore.collection('posts').doc(id);
      if (isCurrentlyLiked) {
        await postRef.update({
          'likes': FieldValue.arrayRemove([uid])
        });
      } else {
        await postRef.update({
          'likes': FieldValue.arrayUnion([uid])
        });
      }
    } catch (e) {
      debugPrint('Error toggling like: $e');
      // Rollback
      if (isCurrentlyLiked) {
        post.likes.add(uid);
      } else {
        post.likes.remove(uid);
      }
      notifyListeners();
    }
  }

  Future<void> likePost(String id) async {
    if (!isPostLiked(id)) {
      await toggleLike(id);
    }
  }

  Future<void> addPost(PostModel newPost) async {
    try {
      final docRef = await _firestore.collection('posts').add(newPost.toMap());
      final postWithId = PostModel(
        id: docRef.id,
        authorId: newPost.authorId,
        caption: newPost.caption,
        postImageUrl: newPost.postImageUrl,
        coverArtUrl: newPost.coverArtUrl,
        trackTitle: newPost.trackTitle,
        trackArtist: newPost.trackArtist,
        likes: newPost.likes,
        createdAt: newPost.createdAt ?? DateTime.now(),
      );
      
      // Add author info for immediate display
      final uid = _auth.currentUser?.uid;
      if (uid != null) {
        final userDoc = await _firestore.collection('users').doc(uid).get();
        if (userDoc.exists) {
          postWithId.authorUsername = userDoc.data()?['username'];
          postWithId.authorProfileImageUrl = sanitizeImageUrl(userDoc.data()?['profileImageUrl'] as String?);
        }
      }
      
      _posts.insert(0, postWithId);
      notifyListeners();
    } catch (e) {
      debugPrint('Error adding post: $e');
    }
  }

  Future<bool> deletePost(String postId) async {
    try {
      await _firestore.collection('posts').doc(postId).delete();
      _posts.removeWhere((p) => p.id == postId);
      notifyListeners();
      return true;
    } catch (e) {
      debugPrint('Error deleting post: $e');
      return false;
    }
  }

  Stream<List<CommentModel>> getCommentsStream(String postId) {
    return _firestore
        .collection('posts')
        .doc(postId)
        .collection('comments')
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => CommentModel.fromMap(doc.data(), doc.id))
            .toList());
  }

  Future<void> addComment(String postId, String text) async {
    final uid = _auth.currentUser?.uid;
    final trimmed = text.trim();
    if (uid == null || trimmed.isEmpty) return;

    String username = 'User';
    String? profileImageUrl;
    final userDoc = await _firestore.collection('users').doc(uid).get();
    if (userDoc.exists) {
      final data = userDoc.data()!;
      username = (data['username'] as String?)?.isNotEmpty == true
          ? data['username'] as String
          : (data['name'] as String? ?? 'User');
      profileImageUrl = sanitizeImageUrl(data['profileImageUrl'] as String?);
    }

    await _firestore
        .collection('posts')
        .doc(postId)
        .collection('comments')
        .add({
      'authorId': uid,
      'authorUsername': username,
      'authorProfileImageUrl': profileImageUrl,
      'text': trimmed,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> deleteComment(String postId, String commentId) async {
    try {
      await _firestore
          .collection('posts')
          .doc(postId)
          .collection('comments')
          .doc(commentId)
          .delete();
    } catch (e) {
      debugPrint('Error deleting comment: $e');
    }
  }
}