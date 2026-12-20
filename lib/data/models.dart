import 'package:cloud_firestore/cloud_firestore.dart';

import 'music_models.dart';

DateTime? _ts(Object? v) {
  if (v is Timestamp) return v.toDate();
  if (v is int) return DateTime.fromMillisecondsSinceEpoch(v);
  if (v is num) return DateTime.fromMillisecondsSinceEpoch(v.toInt());
  return null;
}

String? cleanUrl(Object? raw) {
  if (raw is! String) return null;
  final s = raw.trim();
  if (s.isEmpty || s == 'null') return null;
  final uri = Uri.tryParse(s);
  if (uri == null || !(uri.scheme == 'http' || uri.scheme == 'https') || uri.host.isEmpty) {
    return null;
  }
  return s;
}

class NowPlaying {
  const NowPlaying({required this.track, required this.at, this.roomId});
  final Track track;
  final DateTime at;
  final String? roomId;

  /// Considered live for 10 minutes after the last update.
  bool get isFresh => DateTime.now().difference(at) < const Duration(minutes: 10);

  static NowPlaying? fromMap(Object? raw) {
    if (raw is! Map) return null;
    final track = Track.fromMap(raw['track']);
    final at = _ts(raw['at']);
    if (track == null || at == null) return null;
    return NowPlaying(track: track, at: at, roomId: raw['roomId'] as String?);
  }
}

class AppUser {
  const AppUser({
    required this.uid,
    required this.username,
    required this.name,
    this.bio,
    this.photoUrl,
    this.createdAt,
    this.nowPlaying,
    this.favoriteTrack,
  });

  final String uid;
  final String username;
  final String name;
  final String? bio;
  final String? photoUrl;
  final DateTime? createdAt;
  final NowPlaying? nowPlaying;
  final Track? favoriteTrack;

  String get displayName => name.trim().isNotEmpty ? name : username;
  String get handle => '@$username';
  bool get needsSetup => username.isEmpty || username.startsWith('user_');

  factory AppUser.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) =>
      AppUser.fromMap(doc.data() ?? const {}, doc.id);

  factory AppUser.fromMap(Map<String, dynamic> d, String id) => AppUser(
        uid: id,
        username: (d['username'] as String?) ?? '',
        name: (d['name'] as String?) ?? '',
        bio: d['bio'] as String?,
        photoUrl: cleanUrl(d['photoUrl'] ?? d['profileImageUrl']),
        createdAt: _ts(d['createdAt']),
        nowPlaying: NowPlaying.fromMap(d['nowPlaying']),
        favoriteTrack: Track.fromMap(d['favoriteTrack']),
      );
}

class Post {
  Post({
    required this.id,
    required this.authorId,
    required this.caption,
    this.track,
    this.photoUrl,
    List<String>? likes,
    this.commentCount = 0,
    this.createdAt,
  }) : likes = likes ?? [];

  final String id;
  final String authorId;
  final String caption;
  final Track? track;
  final String? photoUrl;
  final List<String> likes;
  int commentCount;
  final DateTime? createdAt;

  /// Joined client-side from the author's profile.
  AppUser? author;

  int get likeCount => likes.length;
  bool likedBy(String? uid) => uid != null && likes.contains(uid);

  factory Post.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const {};
    var track = Track.fromMap(d['track']);
    // Legacy posts stored loose fields.
    if (track == null && (d['trackTitle'] as String?)?.isNotEmpty == true) {
      track = Track(
        id: '',
        title: d['trackTitle'] as String,
        artist: (d['trackArtist'] as String?) ?? '',
        coverUrl: cleanUrl(d['coverArtUrl']),
      );
    }
    return Post(
      id: doc.id,
      authorId: (d['authorId'] as String?) ?? '',
      caption: (d['caption'] as String?) ?? '',
      track: track,
      photoUrl: cleanUrl(d['photoUrl'] ?? d['postImageUrl']),
      likes: List<String>.from((d['likes'] as List?) ?? const []),
      commentCount: (d['commentCount'] as num?)?.toInt() ?? 0,
      createdAt: _ts(d['createdAt']),
    );
  }
}

class Comment {
  const Comment({
    required this.id,
    required this.authorId,
    required this.authorName,
    this.authorPhotoUrl,
    required this.text,
    this.createdAt,
  });

  final String id;
  final String authorId;
  final String authorName;
  final String? authorPhotoUrl;
  final String text;
  final DateTime? createdAt;

  factory Comment.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const {};
    return Comment(
      id: doc.id,
      authorId: (d['authorId'] as String?) ?? '',
      authorName: (d['authorUsername'] as String?) ?? 'someone',
      authorPhotoUrl: cleanUrl(d['authorProfileImageUrl']),
      text: (d['text'] as String?) ?? '',
      createdAt: _ts(d['createdAt']),
    );
  }
}

class ChatThread {
  const ChatThread({
    required this.id,
    required this.users,
    this.lastText,
    this.lastAuthorId,
    this.updatedAt,
    this.readAt = const {},
  });

  final String id;
  final List<String> users;
  final String? lastText;
  final String? lastAuthorId;
  final DateTime? updatedAt;
  final Map<String, DateTime> readAt;

  String otherUser(String me) => users.firstWhere((u) => u != me, orElse: () => me);

  bool unreadFor(String me) {
    if (lastAuthorId == null || lastAuthorId == me || updatedAt == null) return false;
    final read = readAt[me];
    return read == null || read.isBefore(updatedAt!);
  }

  factory ChatThread.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const {};
    final last = d['lastMessage'] as Map<String, dynamic>?;
    final reads = <String, DateTime>{};
    (d['readAt'] as Map<String, dynamic>? ?? const {}).forEach((k, v) {
      final t = _ts(v);
      if (t != null) reads[k] = t;
    });
    return ChatThread(
      id: doc.id,
      users: List<String>.from((d['users'] as List?) ?? const []),
      lastText: last?['text'] as String?,
      lastAuthorId: last?['authorId'] as String?,
      updatedAt: _ts(d['updatedAt']) ?? _ts(last?['createdAt']),
      readAt: reads,
    );
  }
}

enum MessageKind { text, image, audio, file, track, unknown }

class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.authorId,
    required this.kind,
    required this.createdAt,
    this.text,
    this.uri,
    this.name,
    this.size,
    this.durationMs,
    this.track,
    this.pending = false,
  });

  final String id;
  final String authorId;
  final MessageKind kind;
  final DateTime createdAt;
  final String? text;
  final String? uri;
  final String? name;
  final int? size;
  final int? durationMs;
  final Track? track;
  final bool pending;

  factory ChatMessage.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const {};
    final type = d['type'] as String? ?? 'text';
    final kind = switch (type) {
      'text' => MessageKind.text,
      'image' => MessageKind.image,
      'audio' => MessageKind.audio,
      'file' => MessageKind.file,
      'track' => MessageKind.track,
      _ => MessageKind.unknown,
    };
    var track = Track.fromMap(d['track']);
    if (kind == MessageKind.track && track == null && d['title'] != null) {
      track = Track(id: '', title: d['title'] as String, artist: (d['artist'] as String?) ?? '');
    }
    return ChatMessage(
      id: doc.id,
      authorId: (d['authorId'] as String?) ?? '',
      kind: kind,
      createdAt: _ts(d['createdAt']) ?? DateTime.now(),
      text: d['text'] as String?,
      uri: cleanUrl(d['uri']),
      name: d['name'] as String?,
      size: (d['size'] as num?)?.toInt(),
      durationMs: (d['durationMs'] as num?)?.toInt(),
      track: track,
      pending: doc.metadata.hasPendingWrites,
    );
  }
}

enum DjMode { host, everyone }

/// A listening room: everyone in it hears the same track at the same position.
class Room {
  const Room({
    required this.id,
    required this.name,
    required this.hostId,
    required this.hostName,
    this.hostPhotoUrl,
    this.track,
    this.isPlaying = false,
    this.positionMs = 0,
    this.stateAt,
    this.memberIds = const [],
    this.queue = const [],
    this.djMode = DjMode.host,
    this.isPublic = true,
    this.lastActive,
    this.fullTracks = false,
  });

  /// True when the host plays full tracks through Spotify; false when the
  /// room runs on 30-second previews everyone can hear.
  final bool fullTracks;

  /// How long the current track lasts in this room's timeline.
  Duration get trackLength => fullTracks && (track?.durationMs ?? 0) > 0
      ? track!.duration
      : const Duration(seconds: 30);

  final String id;
  final String name;
  final String hostId;
  final String hostName;
  final String? hostPhotoUrl;
  final Track? track;
  final bool isPlaying;
  final int positionMs;

  /// Server time when [positionMs] was recorded.
  final DateTime? stateAt;
  final List<String> memberIds;
  final List<Track> queue;
  final DjMode djMode;
  final bool isPublic;
  final DateTime? lastActive;

  bool canControl(String? uid) =>
      uid != null && (uid == hostId || (djMode == DjMode.everyone && memberIds.contains(uid)));

  /// Where playback should be right now, given the offset between this
  /// device's clock and the server's.
  Duration positionAt(DateTime serverNow) {
    if (!isPlaying || stateAt == null) return Duration(milliseconds: positionMs);
    final elapsed = serverNow.difference(stateAt!).inMilliseconds;
    return Duration(milliseconds: positionMs + (elapsed < 0 ? 0 : elapsed));
  }

  bool get isLive =>
      lastActive != null && DateTime.now().difference(lastActive!) < const Duration(hours: 2);

  factory Room.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const {};
    return Room(
      id: doc.id,
      name: (d['name'] as String?) ?? 'Listening room',
      hostId: (d['hostId'] as String?) ?? '',
      hostName: (d['hostName'] as String?) ?? '',
      hostPhotoUrl: cleanUrl(d['hostPhotoUrl']),
      track: Track.fromMap(d['track']),
      isPlaying: d['isPlaying'] as bool? ?? false,
      positionMs: (d['positionMs'] as num?)?.toInt() ?? 0,
      // A local pending write has no server time yet: treat it as "now".
      stateAt: _ts(d['stateAt']) ?? (doc.metadata.hasPendingWrites ? DateTime.now() : null),
      memberIds: List<String>.from((d['memberIds'] as List?) ?? const []),
      queue: ((d['queue'] as List?) ?? const [])
          .map(Track.fromMap)
          .whereType<Track>()
          .toList(),
      djMode: d['djMode'] == 'everyone' ? DjMode.everyone : DjMode.host,
      isPublic: d['isPublic'] as bool? ?? true,
      lastActive: _ts(d['lastActive']),
      fullTracks: d['fullTracks'] as bool? ?? false,
    );
  }
}

class RoomMessage {
  const RoomMessage({
    required this.id,
    required this.authorId,
    required this.authorName,
    required this.text,
    required this.createdAt,
    this.isReaction = false,
  });

  final String id;
  final String authorId;
  final String authorName;
  final String text;
  final DateTime createdAt;
  final bool isReaction;

  factory RoomMessage.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const {};
    return RoomMessage(
      id: doc.id,
      authorId: (d['authorId'] as String?) ?? '',
      authorName: (d['authorName'] as String?) ?? '',
      text: (d['text'] as String?) ?? '',
      createdAt: _ts(d['createdAt']) ?? DateTime.now(),
      isReaction: d['type'] == 'reaction',
    );
  }
}
