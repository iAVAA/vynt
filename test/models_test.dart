import 'package:flutter_test/flutter_test.dart';
import 'package:vynt/data/models.dart';
import 'package:vynt/data/music_models.dart';

void main() {
  group('Track', () {
    test('parses a Deezer track', () {
      final t = Track.fromDeezer({
        'id': 3135556,
        'title': 'Harder, Better, Faster, Stronger',
        'title_short': 'Harder, Better, Faster, Stronger',
        'duration': 224,
        'preview': 'https://cdn.example/preview.mp3',
        'explicit_lyrics': false,
        'isrc': 'GBDUW0000059',
        'artist': {'id': 27, 'name': 'Daft Punk'},
        'album': {'id': 302127, 'title': 'Discovery', 'cover_xl': 'https://img/xl.jpg', 'cover_medium': 'https://img/m.jpg'},
      });
      expect(t.id, '3135556');
      expect(t.artist, 'Daft Punk');
      expect(t.album, 'Discovery');
      expect(t.duration, const Duration(seconds: 224));
      expect(t.coverUrl, 'https://img/xl.jpg');
      expect(t.thumb, 'https://img/m.jpg');
      expect(t.isrc, 'GBDUW0000059');
    });

    test('round-trips through a Firestore map without the preview link', () {
      const t = Track(id: '1', title: 'Song', artist: 'Artist', previewUrl: 'https://x', durationMs: 1000);
      final back = Track.fromMap(t.toMap())!;
      expect(back.title, 'Song');
      expect(back.previewUrl, isNull, reason: 'preview links expire, so they are not stored');
      expect(back.durationMs, 1000);
    });

    test('album tracks inherit the album cover', () {
      final album = Album.fromDeezer({
        'id': 1,
        'title': 'LP',
        'cover_xl': 'https://img/lp.jpg',
        'artist': {'id': 9, 'name': 'Band'},
        'tracks': {
          'data': [
            {'id': 5, 'title': 'One', 'duration': 60, 'artist': {'id': 9, 'name': 'Band'}},
          ],
        },
      });
      expect(album.tracks.single.coverUrl, 'https://img/lp.jpg');
      expect(album.tracks.single.albumId, '1');
      expect(album.totalDuration, const Duration(seconds: 60));
    });
  });

  group('Room', () {
    test('position advances with the server clock while playing', () {
      final at = DateTime(2026, 1, 1, 12);
      final room = Room(id: 'r', name: 'n', hostId: 'h', hostName: 'H', isPlaying: true, positionMs: 5000, stateAt: at);
      expect(room.positionAt(at.add(const Duration(seconds: 3))), const Duration(seconds: 8));
    });

    test('position is frozen while paused', () {
      final at = DateTime(2026, 1, 1, 12);
      final room = Room(id: 'r', name: 'n', hostId: 'h', hostName: 'H', isPlaying: false, positionMs: 5000, stateAt: at);
      expect(room.positionAt(at.add(const Duration(minutes: 1))), const Duration(seconds: 5));
    });

    test('preview rooms last 30 seconds, full-track rooms the whole song', () {
      const track = Track(id: '1', title: 's', artist: 'a', durationMs: 200000);
      expect(const Room(id: 'r', name: 'n', hostId: 'h', hostName: 'H', track: track).trackLength, const Duration(seconds: 30));
      expect(const Room(id: 'r', name: 'n', hostId: 'h', hostName: 'H', track: track, fullTracks: true).trackLength,
          const Duration(milliseconds: 200000));
    });

    test('only the host controls unless everyone can DJ', () {
      const host = Room(id: 'r', name: 'n', hostId: 'h', hostName: 'H', memberIds: ['h', 'm']);
      const open = Room(id: 'r', name: 'n', hostId: 'h', hostName: 'H', memberIds: ['h', 'm'], djMode: DjMode.everyone);
      expect(host.canControl('h'), isTrue);
      expect(host.canControl('m'), isFalse);
      expect(open.canControl('m'), isTrue);
      expect(open.canControl('stranger'), isFalse);
    });
  });

  test('cleanUrl rejects junk', () {
    expect(cleanUrl('null'), isNull);
    expect(cleanUrl('asset:foo.png'), isNull);
    expect(cleanUrl(' https://a.b/c.jpg '), 'https://a.b/c.jpg');
  });
}
