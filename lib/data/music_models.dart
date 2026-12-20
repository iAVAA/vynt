/// Source-agnostic music models. Tracks are embedded in posts, chat messages
/// and listening rooms, so they serialize to plain maps.
library;

class Track {
  const Track({
    required this.id,
    required this.title,
    required this.artist,
    this.artistId,
    this.album,
    this.albumId,
    this.coverUrl,
    this.coverSmallUrl,
    this.previewUrl,
    this.durationMs = 0,
    this.isrc,
    this.explicit = false,
    this.spotifyUri,
  });

  /// Deezer track id (the catalog we browse with). Empty for legacy posts.
  final String id;
  final String title;
  final String artist;
  final String? artistId;
  final String? album;
  final String? albumId;
  final String? coverUrl;
  final String? coverSmallUrl;

  /// 30-second preview. Deezer preview links expire, so the player refreshes
  /// them by [id] before playing.
  final String? previewUrl;
  final int durationMs;
  final String? isrc;
  final bool explicit;
  final String? spotifyUri;

  String get thumb => coverSmallUrl ?? coverUrl ?? '';
  Duration get duration => Duration(milliseconds: durationMs);
  bool get hasCatalogId => id.isNotEmpty;

  Track copyWith({String? previewUrl, String? isrc, String? spotifyUri, String? coverUrl, String? coverSmallUrl, String? album, String? albumId}) => Track(
        id: id,
        title: title,
        artist: artist,
        artistId: artistId,
        album: album ?? this.album,
        albumId: albumId ?? this.albumId,
        coverUrl: coverUrl ?? this.coverUrl,
        coverSmallUrl: coverSmallUrl ?? this.coverSmallUrl,
        previewUrl: previewUrl ?? this.previewUrl,
        durationMs: durationMs,
        isrc: isrc ?? this.isrc,
        explicit: explicit,
        spotifyUri: spotifyUri ?? this.spotifyUri,
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'title': title,
        'artist': artist,
        if (artistId != null) 'artistId': artistId,
        if (album != null) 'album': album,
        if (albumId != null) 'albumId': albumId,
        if (coverUrl != null) 'coverUrl': coverUrl,
        if (coverSmallUrl != null) 'coverSmallUrl': coverSmallUrl,
        'durationMs': durationMs,
        if (isrc != null) 'isrc': isrc,
        'explicit': explicit,
        if (spotifyUri != null) 'spotifyUri': spotifyUri,
      };

  static Track? fromMap(Object? raw) {
    if (raw is! Map) return null;
    final m = raw.cast<String, dynamic>();
    final title = m['title'] as String?;
    if (title == null || title.isEmpty) return null;
    return Track(
      id: '${m['id'] ?? ''}',
      title: title,
      artist: m['artist'] as String? ?? '',
      artistId: m['artistId']?.toString(),
      album: m['album'] as String?,
      albumId: m['albumId']?.toString(),
      coverUrl: m['coverUrl'] as String?,
      coverSmallUrl: m['coverSmallUrl'] as String?,
      previewUrl: m['previewUrl'] as String?,
      durationMs: (m['durationMs'] as num?)?.toInt() ?? 0,
      isrc: m['isrc'] as String?,
      explicit: m['explicit'] as bool? ?? false,
      spotifyUri: m['spotifyUri'] as String?,
    );
  }

  /// Parses a Deezer track object. [album] fills in cover art for album
  /// track listings, where Deezer omits it.
  factory Track.fromDeezer(Map<String, dynamic> j, {Album? album}) {
    final a = j['album'] as Map<String, dynamic>?;
    final artist = j['artist'] as Map<String, dynamic>?;
    return Track(
      id: '${j['id']}',
      title: (j['title_short'] ?? j['title'] ?? '') as String,
      artist: (artist?['name'] ?? album?.artist ?? '') as String,
      artistId: artist?['id']?.toString() ?? album?.artistId,
      album: (a?['title'] as String?) ?? album?.title,
      albumId: a?['id']?.toString() ?? album?.id,
      coverUrl: (a?['cover_xl'] ?? a?['cover_big']) as String? ?? album?.coverUrl,
      coverSmallUrl: (a?['cover_medium']) as String? ?? album?.coverSmallUrl,
      previewUrl: (j['preview'] as String?)?.isNotEmpty == true ? j['preview'] as String : null,
      durationMs: ((j['duration'] as num?) ?? 0).toInt() * 1000,
      isrc: j['isrc'] as String?,
      explicit: j['explicit_lyrics'] as bool? ?? false,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is Track && other.id == id && other.title == title;

  @override
  int get hashCode => Object.hash(id, title);
}

class Album {
  const Album({
    required this.id,
    required this.title,
    required this.artist,
    this.artistId,
    this.coverUrl,
    this.coverSmallUrl,
    this.releaseDate,
    this.trackCount,
    this.label,
    this.tracks = const [],
  });

  final String id;
  final String title;
  final String artist;
  final String? artistId;
  final String? coverUrl;
  final String? coverSmallUrl;
  final DateTime? releaseDate;
  final int? trackCount;
  final String? label;
  final List<Track> tracks;

  Duration get totalDuration =>
      tracks.fold(Duration.zero, (sum, t) => sum + t.duration);

  factory Album.fromDeezer(Map<String, dynamic> j) {
    final artist = j['artist'] as Map<String, dynamic>?;
    final base = Album(
      id: '${j['id']}',
      title: (j['title'] ?? '') as String,
      artist: (artist?['name'] ?? '') as String,
      artistId: artist?['id']?.toString(),
      coverUrl: (j['cover_xl'] ?? j['cover_big']) as String?,
      coverSmallUrl: j['cover_medium'] as String?,
      releaseDate: DateTime.tryParse('${j['release_date'] ?? ''}'),
      trackCount: (j['nb_tracks'] as num?)?.toInt(),
      label: j['label'] as String?,
    );
    final rawTracks = (j['tracks'] as Map<String, dynamic>?)?['data'] as List?;
    if (rawTracks == null) return base;
    return Album(
      id: base.id,
      title: base.title,
      artist: base.artist,
      artistId: base.artistId,
      coverUrl: base.coverUrl,
      coverSmallUrl: base.coverSmallUrl,
      releaseDate: base.releaseDate,
      trackCount: base.trackCount,
      label: base.label,
      tracks: rawTracks
          .cast<Map<String, dynamic>>()
          .map((t) => Track.fromDeezer(t, album: base))
          .toList(),
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'title': title,
        'artist': artist,
        if (artistId != null) 'artistId': artistId,
        if (coverUrl != null) 'coverUrl': coverUrl,
        if (coverSmallUrl != null) 'coverSmallUrl': coverSmallUrl,
      };

  static Album? fromMap(Object? raw) {
    if (raw is! Map) return null;
    final m = raw.cast<String, dynamic>();
    return Album(
      id: '${m['id'] ?? ''}',
      title: m['title'] as String? ?? '',
      artist: m['artist'] as String? ?? '',
      artistId: m['artistId'] as String?,
      coverUrl: m['coverUrl'] as String?,
      coverSmallUrl: m['coverSmallUrl'] as String?,
    );
  }
}

class Artist {
  const Artist({required this.id, required this.name, this.pictureUrl, this.fans});

  final String id;
  final String name;
  final String? pictureUrl;
  final int? fans;

  factory Artist.fromDeezer(Map<String, dynamic> j) => Artist(
        id: '${j['id']}',
        name: (j['name'] ?? '') as String,
        pictureUrl: (j['picture_xl'] ?? j['picture_big'] ?? j['picture_medium']) as String?,
        fans: (j['nb_fan'] as num?)?.toInt(),
      );
}

String formatDuration(Duration d) {
  final m = d.inMinutes;
  final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
  if (m >= 60) {
    return '${d.inHours}:${m.remainder(60).toString().padLeft(2, '0')}:$s';
  }
  return '$m:$s';
}
