import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:vynt/widgets/common/safe_network_image.dart';

class CommentModel {
  final String id;
  final String authorId;
  final String authorUsername;
  final String? authorProfileImageUrl;
  final String text;
  final DateTime? createdAt;

  CommentModel({
    required this.id,
    required this.authorId,
    required this.authorUsername,
    this.authorProfileImageUrl,
    required this.text,
    this.createdAt,
  });

  factory CommentModel.fromMap(Map<String, dynamic> data, String id) {
    final rawCreatedAt = data['createdAt'];
    DateTime? createdAt;
    if (rawCreatedAt is Timestamp) {
      createdAt = rawCreatedAt.toDate();
    }
    return CommentModel(
      id: id,
      authorId: data['authorId'] as String? ?? '',
      authorUsername: data['authorUsername'] as String? ?? 'User',
      authorProfileImageUrl:
          sanitizeImageUrl(data['authorProfileImageUrl'] as String?),
      text: data['text'] as String? ?? '',
      createdAt: createdAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'authorId': authorId,
      'authorUsername': authorUsername,
      'authorProfileImageUrl': authorProfileImageUrl,
      'text': text,
      'createdAt': createdAt != null
          ? Timestamp.fromDate(createdAt!)
          : FieldValue.serverTimestamp(),
    };
  }
}
