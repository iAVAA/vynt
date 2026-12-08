import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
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
        notifyListeners();
      }
    });
  }

  Future<void> fetchPosts() async {
    _isLoading = true;
    notifyListeners();

    try {
      final snapshot = await _firestore.collection('posts').orderBy('createdAt', descending: true).get();
      
      List<PostModel> fetchedPosts = [];
      for (var doc in snapshot.docs) {
        final post = PostModel.fromMap(doc.data(), doc.id);
        
        // Fetch author details
        final userDoc = await _firestore.collection('users').doc(post.authorId).get();
        if (userDoc.exists) {
          final authorData = userDoc.data()!;
          post.authorUsername = authorData['username'];
          post.authorProfileImageUrl = sanitizeImageUrl(authorData['profileImageUrl'] as String?);
        }
        fetchedPosts.add(post);
      }
      _posts = fetchedPosts;
    } catch (e) {
      debugPrint('Error fetching posts: $e');
    }

    _isLoading = false;
    notifyListeners();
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
}