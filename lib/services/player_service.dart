import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/music_catalog.dart';
import '../data/music_models.dart';
import 'spotify_service.dart';

enum PlaybackSource { preview, spotify }

/// One app-wide player. Plays 30-second previews in-app, or hands the track to
/// Spotify when the user has linked a Premium account and turned that on.
///
/// Position is exposed as a separate [ValueListenable] so the progress bar can
/// tick without rebuilding everything that watches the player.
class PlayerService extends ChangeNotifier {
  PlayerService({required this.catalog, required this.spotify}) {
    _player.setReleaseMode(ReleaseMode.stop);
    _subs.addAll([
      _player.onPositionChanged.listen((p) => position.value = p),
      _player.onDurationChanged.listen((d) {
        _duration = d;
        notifyListeners();
      }),
      _player.onPlayerStateChanged.listen((s) {
        final playing = s == PlayerState.playing;
        if (playing != _isPlaying) {
          _isPlaying = playing;
          notifyListeners();
        }
      }),
      _player.onPlayerComplete.listen((_) {
        position.value = Duration.zero;
        _isPlaying = false;
        notifyListeners();
        onComplete?.call();
      }),
    ]);
  }

  final MusicCatalog catalog;
  final SpotifyService spotify;
  final AudioPlayer _player = AudioPlayer(playerId: 'vynt-main');
  final List<StreamSubscription<dynamic>> _subs = [];

  /// Called when a track ends (used by rooms to advance the queue).
  VoidCallback? onComplete;

  /// Called whenever a new track starts, for "now playing" presence.
  void Function(Track track)? onTrackStarted;

  Track? _track;
  bool _isPlaying = false;
  bool _loading = false;
  Duration _duration = Duration.zero;
  PlaybackSource _source = PlaybackSource.preview;
  String? _notice;
  bool preferSpotify = false;

  /// Set while playback is driven by a listening room, so presence can
  /// show "in a room" with a join button.
  String? get roomId => _roomId;
  String? _roomId;
  set roomId(String? id) {
    final left = _roomId != null && id == null;
    _roomId = id;
    if (left) onRoomLeft?.call();
  }

  /// Called when this device stops following a listening room.
  VoidCallback? onRoomLeft;

  Future<void> loadPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    preferSpotify = prefs.getBool('prefer_spotify') ?? false;
    notifyListeners();
  }

  Future<void> setPreferSpotify(bool v) async {
    preferSpotify = v;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('prefer_spotify', v);
  }

  Timer? _spotifyTicker;

  /// Spotify plays on another app, so we advance the position locally.
  void _tickSpotify() {
    _spotifyTicker?.cancel();
    if (_source != PlaybackSource.spotify || !_isPlaying) return;
    _spotifyTicker = Timer.periodic(const Duration(milliseconds: 500), (_) {
      final next = position.value + const Duration(milliseconds: 500);
      if (_duration > Duration.zero && next >= _duration) {
        _spotifyTicker?.cancel();
        _isPlaying = false;
        notifyListeners();
        onComplete?.call();
        return;
      }
      position.value = next;
    });
  }

  final ValueNotifier<Duration> position = ValueNotifier(Duration.zero);

  Track? get track => _track;
  bool get isPlaying => _isPlaying;
  bool get loading => _loading;
  Duration get duration => _duration;
  PlaybackSource get source => _source;
  String? get notice => _notice;

  bool isCurrent(Track t) => _track != null && _track!.id == t.id && _track!.title == t.title;

  void clearNotice() {
    _notice = null;
  }

  /// Toggles [t]: pauses if it's the current playing track, else plays it.
  Future<void> toggle(Track t) async {
    if (isCurrent(t) && _isPlaying) return pause();
    if (isCurrent(t) && !_isPlaying && _source == PlaybackSource.preview && position.value > Duration.zero) {
      await _player.resume();
      return;
    }
    return play(t);
  }

  Future<void> play(Track t, {Duration at = Duration.zero, bool allowSpotify = true}) async {
    _track = t;
    _loading = true;
    _notice = null;
    position.value = at;
    notifyListeners();

    try {
      if (allowSpotify && preferSpotify && spotify.isConnected) {
        final result = await spotify.play(t, position: at);
        if (result == SpotifyPlayResult.ok) {
          await _player.stop();
          _source = PlaybackSource.spotify;
          _isPlaying = true;
          _duration = t.duration;
          _tickSpotify();
          onTrackStarted?.call(t);
          return;
        }
        _notice = result.message;
      }
      await _playPreview(t, at);
    } catch (e) {
      debugPrint('Playback failed: $e');
      _notice = 'This track can’t be played right now.';
      _isPlaying = false;
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<void> _playPreview(Track t, Duration at) async {
    _spotifyTicker?.cancel();
    var url = t.previewUrl;
    // Deezer preview links are signed and expire: fetch a fresh one.
    if (t.hasCatalogId) {
      try {
        final fresh = await catalog.track(t.id);
        url = fresh.previewUrl ?? url;
      } catch (_) {}
    }
    if (url == null) {
      _notice = 'No preview is available for this track.';
      _isPlaying = false;
      return;
    }
    _source = PlaybackSource.preview;
    await _player.stop();
    await _player.play(UrlSource(url), position: at);
    // Previews are 30s; if the requested position is past the end, it ends.
    onTrackStarted?.call(t);
  }

  Future<void> pause() async {
    if (_source == PlaybackSource.spotify) {
      await spotify.pause();
      _isPlaying = false;
      _spotifyTicker?.cancel();
      notifyListeners();
    } else {
      await _player.pause();
    }
  }

  Future<void> resume() async {
    if (_track == null) return;
    if (_source == PlaybackSource.spotify) {
      await spotify.play(_track!, position: position.value);
      _isPlaying = true;
      _tickSpotify();
      notifyListeners();
    } else {
      await _player.resume();
    }
  }

  Future<void> seek(Duration to) async {
    position.value = to;
    if (_source == PlaybackSource.spotify) {
      await spotify.seek(to);
    } else {
      await _player.seek(to);
    }
  }

  Future<void> stop() async {
    await _player.stop();
    if (_source == PlaybackSource.spotify && _isPlaying) await spotify.pause();
    _track = null;
    _isPlaying = false;
    position.value = Duration.zero;
    notifyListeners();
  }

  @override
  void dispose() {
    _spotifyTicker?.cancel();
    for (final s in _subs) {
      s.cancel();
    }
    _player.dispose();
    position.dispose();
    super.dispose();
  }
}
