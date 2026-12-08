class TrackItem {
  final String id;
  final String title;
  final String artist;
  final String coverAsset;
  final String duration;

  const TrackItem({
    required this.id,
    required this.title,
    required this.artist,
    required this.coverAsset,
    required this.duration,
  });

  String get coverUrl => 'asset:$coverAsset';
}

const List<TrackItem> kSampleTracks = [
  TrackItem(
    id: 'track_1',
    title: 'Midnight Vinyl',
    artist: 'Luna Echo',
    coverAsset: 'assets/test_pictures/cover_art/1.jpeg',
    duration: '3:24',
  ),
  TrackItem(
    id: 'track_2',
    title: 'Neon Drift',
    artist: 'Kairo',
    coverAsset: 'assets/test_pictures/cover_art/2.jpeg',
    duration: '2:58',
  ),
  TrackItem(
    id: 'track_3',
    title: 'Velvet Horizon',
    artist: 'Solis & Vance',
    coverAsset: 'assets/test_pictures/cover_art/3.jpeg',
    duration: '4:12',
  ),
  TrackItem(
    id: 'track_4',
    title: 'Afterglow',
    artist: 'Mira',
    coverAsset: 'assets/test_pictures/cover_art/4.jpeg',
    duration: '3:45',
  ),
  TrackItem(
    id: 'track_5',
    title: 'Golden Hourgroove',
    artist: 'The Analogues',
    coverAsset: 'assets/test_pictures/cover_art/5.jpeg',
    duration: '3:11',
  ),
  TrackItem(
    id: 'track_6',
    title: 'Electric Bloom',
    artist: 'Nora V',
    coverAsset: 'assets/test_pictures/cover_art/6.jpeg',
    duration: '3:37',
  ),
  TrackItem(
    id: 'track_7',
    title: 'Deep Indigo',
    artist: 'Sable',
    coverAsset: 'assets/test_pictures/cover_art/7.jpeg',
    duration: '4:03',
  ),
  TrackItem(
    id: 'track_8',
    title: 'City Lights',
    artist: 'Milo & Co.',
    coverAsset: 'assets/test_pictures/cover_art/8.jpeg',
    duration: '2:49',
  ),
  TrackItem(
    id: 'track_9',
    title: 'Starlight Tape',
    artist: 'Aria West',
    coverAsset: 'assets/test_pictures/cover_art/9.jpeg',
    duration: '3:52',
  ),
  TrackItem(
    id: 'track_10',
    title: 'Paper Moon',
    artist: 'Cassian',
    coverAsset: 'assets/test_pictures/cover_art/10.jpeg',
    duration: '3:19',
  ),
];
