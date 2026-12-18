import 'dart:async';

import 'package:flutter/widgets.dart';

import '../data/music_models.dart';
import '../data/users_repo.dart';
import 'player_service.dart';
import 'spotify_service.dart';

/// Publishes what you're listening to (on your profile and to friends):
/// tracks played in Vynt, and, if Spotify is linked, what Spotify is playing.
/// Writes only when the track changes, to keep Firestore usage tiny.
class Presence with WidgetsBindingObserver {
  Presence({required this.users}) {
    WidgetsBinding.instance.addObserver(this);
  }

  final UsersRepo users;
  String? _uid;
  PlayerService? _player;
  SpotifyService? _spotify;
  String? _lastKey;
  DateTime _lastWrite = DateTime(2000);
  Timer? _poll;

  void bind(String? uid, PlayerService player, SpotifyService spotify) {
    _uid = uid;
    _spotify = spotify;
    if (!identical(player, _player)) {
      _player = player;
      player.onTrackStarted = (t) => publish(t, roomId: player.roomId);
      // Don't keep showing a "Join" button for a room you've left.
      player.onRoomLeft = clear;
    }
    _restartPoll();
  }

  void publish(Track t, {String? roomId}) {
    final uid = _uid;
    if (uid == null) return;
    final key = '${t.id}|${t.title}|$roomId';
    final now = DateTime.now();
    // Same track again within 5 minutes: nothing new to tell anyone.
    if (key == _lastKey && now.difference(_lastWrite) < const Duration(minutes: 5)) return;
    _lastKey = key;
    _lastWrite = now;
    users.setNowPlaying(uid, t, roomId: roomId).catchError((Object _) {});
  }

  /// Removes the "listening now" card, e.g. after leaving a room.
  void clear() {
    final uid = _uid;
    if (uid == null) return;
    _lastKey = null;
    users.setNowPlaying(uid, null).catchError((Object _) {});
  }

  void _restartPoll() {
    _poll?.cancel();
    if (_uid == null || !(_spotify?.isConnected ?? false)) return;
    _poll = Timer.periodic(const Duration(seconds: 45), (_) => _checkSpotify());
    _checkSpotify();
  }

  Future<void> _checkSpotify() async {
    final np = await _spotify?.currentlyPlaying().catchError((Object _) => null);
    if (np != null && np.isPlaying) publish(np.track);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _restartPoll();
    } else if (state == AppLifecycleState.paused) {
      _poll?.cancel();
    }
  }

  void dispose() {
    _poll?.cancel();
    WidgetsBinding.instance.removeObserver(this);
  }
}
