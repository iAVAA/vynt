import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:vynt/widgets/common/safe_network_image.dart';

class UserModel {
  final String uid;
  final String email;
  final String name;
  final String username;
  final String? bio;
  final String? profileImageUrl;
  final DateTime? createdAt;

  UserModel({
    required this.uid,
    required this.email,
    required this.name,
    required this.username,
    this.bio,
    this.profileImageUrl,
    this.createdAt,
  });

  factory UserModel.fromMap(Map<String, dynamic> data) {
    return UserModel(
      uid: data['uid'] ?? '',
      email: data['email'] ?? '',
      name: data['name'] ?? '',
      username: data['username'] ?? '',
      bio: data['bio'],
      profileImageUrl: sanitizeImageUrl(data['profileImageUrl'] as String?),
      createdAt: data['createdAt'] != null
          ? (data['createdAt'] as Timestamp).toDate()
          : null,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'uid': uid,
      'email': email,
      'name': name,
      'username': username,
      'bio': bio,
      'profileImageUrl': profileImageUrl,
      'createdAt': createdAt != null ? Timestamp.fromDate(createdAt!) : FieldValue.serverTimestamp(),
    };
  }
}
