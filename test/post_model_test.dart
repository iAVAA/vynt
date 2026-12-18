import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vynt/models/post_model.dart';

void main() {
  group('PostModel', () {
    test('fromMap parses fields and likes', () {
      final created = DateTime(2026, 1, 2, 3, 4);
      final post = PostModel.fromMap({
        'authorId': 'u1',
        'caption': 'hello',
        'trackTitle': 'Song',
        'trackArtist': 'Artist',
        'likes': ['u2', 'u3'],
        'createdAt': Timestamp.fromDate(created),
      }, 'p1');

      expect(post.id, 'p1');
      expect(post.authorId, 'u1');
      expect(post.likeCount, 2);
      expect(post.isLikedBy('u2'), isTrue);
      expect(post.isLikedBy('u1'), isFalse);
      expect(post.createdAt, created);
    });

    test('fromMap tolerates missing fields', () {
      final post = PostModel.fromMap({}, 'p2');
      expect(post.caption, '');
      expect(post.likes, isEmpty);
      expect(post.createdAt, isNull);
    });
  });
}
