import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:vynt/widgets/common/safe_network_image.dart';

class PostModel {
  final String id;
  final String authorId;
  final String caption;
  final String? postImageUrl;
  final String? coverArtUrl;
  final String? trackTitle;
  final String? trackArtist;
  final List<String> likes;
  final DateTime? createdAt;

  // Extra properties joined locally (not in db)
  String? authorUsername;
  String? authorProfileImageUrl;

  PostModel({
    required this.id,
    required this.authorId,
    required this.caption,
    this.postImageUrl,
    this.coverArtUrl,
    this.trackTitle,
    this.trackArtist,
    this.likes = const [],
    this.createdAt,
    this.authorUsername,
    this.authorProfileImageUrl,
  });

  factory PostModel.fromMap(Map<String, dynamic> data, String id) {
    return PostModel(
      id: id,
      authorId: data['authorId'] ?? '',
      caption: data['caption'] ?? '',
      postImageUrl: sanitizeImageUrl(data['postImageUrl'] as String?),
      coverArtUrl: sanitizeImageUrl(data['coverArtUrl'] as String?),
      trackTitle: data['trackTitle'] as String?,
      trackArtist: data['trackArtist'] as String?,
      likes: List<String>.from(data['likes'] ?? []),
      createdAt: data['createdAt'] != null
          ? (data['createdAt'] as Timestamp).toDate()
          : null,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'authorId': authorId,
      'caption': caption,
      'postImageUrl': postImageUrl,
      'coverArtUrl': coverArtUrl,
      if (trackTitle != null) 'trackTitle': trackTitle,
      if (trackArtist != null) 'trackArtist': trackArtist,
      'likes': likes,
      'createdAt': createdAt != null
          ? Timestamp.fromDate(createdAt!)
          : FieldValue.serverTimestamp(),
    };
  }

  int get likeCount => likes.length;
  bool isLikedBy(String uid) => likes.contains(uid);
}
