import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../data/models.dart';
import '../data/music_models.dart';
import '../data/posts_repo.dart';
import '../data/users_repo.dart';

enum FeedScope { everyone, following }

class FeedController extends ChangeNotifier {
  FeedController({required this.posts, required this.users});

  final PostsRepo posts;
  final UsersRepo users;

  String? _uid;
  List<String> _following = const [];
  StreamSubscription<List<String>>? _followSub;

  FeedScope _scope = FeedScope.everyone;
  final List<Post> _items = [];
  DocumentSnapshot<Map<String, dynamic>>? _cursor;
  bool _hasMore = true;
  bool _loading = false;
  bool _loadingMore = false;
  bool _loadedOnce = false;
  String? _error;

  FeedScope get scope => _scope;
  List<Post> get items => List.unmodifiable(_items);
  bool get hasMore => _hasMore;
  bool get loading => _loading;
  bool get loadingMore => _loadingMore;
  bool get loadedOnce => _loadedOnce;
  String? get error => _error;
  List<String> get following => _following;

  /// Called by the app when the signed-in user changes.
  void attach(String? uid) {
    if (uid == _uid) return;
    _uid = uid;
    _followSub?.cancel();
    _items.clear();
    _cursor = null;
    _hasMore = true;
    _loadedOnce = false;
    if (uid == null) {
      notifyListeners();
      return;
    }
    _followSub = users.followingIds(uid).listen((ids) {
      final changed = !listEquals(ids, _following);
      _following = ids;
      if (changed && _scope == FeedScope.following) refresh();
      notifyListeners();
    });
    refresh();
  }

  void setScope(FeedScope s) {
    if (s == _scope) return;
    _scope = s;
    refresh();
  }

  Future<void> refresh() async {
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      final page = await posts.page(authors: _scope == FeedScope.following ? _following : null);
      await _hydrate(page.posts);
      _items
        ..clear()
        ..addAll(page.posts);
      _cursor = page.cursor;
      _hasMore = page.hasMore;
    } catch (e) {
      debugPrint('Feed refresh failed: $e');
      _error = 'Couldn’t load the feed. Pull to try again.';
    } finally {
      _loading = false;
      _loadedOnce = true;
      notifyListeners();
    }
  }

  Future<void> loadMore() async {
    if (_loadingMore || _loading || !_hasMore || _cursor == null) return;
    _loadingMore = true;
    notifyListeners();
    try {
      final page = await posts.page(
        after: _cursor,
        authors: _scope == FeedScope.following ? _following : null,
      );
      await _hydrate(page.posts);
      _items.addAll(page.posts.where((p) => !_items.any((e) => e.id == p.id)));
      _cursor = page.cursor;
      _hasMore = page.hasMore;
    } catch (e) {
      debugPrint('Feed loadMore failed: $e');
    } finally {
      _loadingMore = false;
      notifyListeners();
    }
  }

  Future<void> _hydrate(List<Post> list) async {
    final authors = await users.getMany(list.map((p) => p.authorId));
    for (final p in list) {
      p.author = authors[p.authorId];
    }
  }

  Future<void> toggleLike(Post post) async {
    final uid = _uid;
    if (uid == null) return;
    final liked = post.likedBy(uid);
    liked ? post.likes.remove(uid) : post.likes.add(uid);
    notifyListeners();
    try {
      await posts.setLiked(post.id, uid, !liked);
    } catch (e) {
      liked ? post.likes.add(uid) : post.likes.remove(uid);
      notifyListeners();
    }
  }

  Future<void> publish({required AppUser me, required String caption, Track? track, String? photoUrl}) async {
    final post = await posts.create(authorId: me.uid, caption: caption, track: track, photoUrl: photoUrl);
    post.author = me;
    _items.insert(0, post);
    notifyListeners();
  }

  Future<void> delete(Post post) async {
    final i = _items.indexOf(post);
    _items.remove(post);
    notifyListeners();
    try {
      await posts.delete(post.id);
    } catch (e) {
      if (i >= 0) _items.insert(i, post);
      notifyListeners();
      rethrow;
    }
  }

  void bumpComments(Post post, int delta) {
    post.commentCount = (post.commentCount + delta).clamp(0, 1 << 30);
    notifyListeners();
  }

  @override
  void dispose() {
    _followSub?.cancel();
    super.dispose();
  }
}
