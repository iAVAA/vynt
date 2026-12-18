import 'dart:async';

import 'package:flutter/foundation.dart';

import '../data/models.dart';
import '../data/music_models.dart';
import '../data/rooms_repo.dart';
import '../services/player_service.dart';
import '../services/spotify_service.dart';

/// Keeps this device's playback locked to a listening room.
///
/// The room document is the single source of truth. Whenever it changes, the
/// expected position is computed from the server clock and the local player
/// is corrected if it drifts by more than [_tolerance].
class RoomSession extends ChangeNotifier {
  RoomSession({
    required this.roomId,
    required this.me,
    required this.rooms,
    required this.player,
    required this.spotify,
  });

  final String roomId;
  final AppUser me;
  final RoomsRepo rooms;
  final PlayerService player;
  final SpotifyService spotify;

  static const _tolerance = Duration(milliseconds: 1500);

  StreamSubscription<Room?>? _sub;
  Timer? _advanceTimer;
  Timer? _driftTimer;
  Room? _room;
  bool _closed = false;
  bool _listening = true;
  String? _appliedKey;

  Room? get room => _room;
  bool get closed => _closed;
  bool get isHost => _room?.hostId == me.uid;
  bool get canControl => _room?.canControl(me.uid) ?? false;
  bool get listening => _listening;

  /// Whether this device hears the full track (Spotify) or the preview.
  bool get hearingFullTrack =>
      (_room?.fullTracks ?? false) && spotify.isConnected && spotify.isPremium;

  Future<void> start() async {
    await rooms.syncClock(me.uid).catchError((_) {});
    try {
      await rooms.join(roomId, me.uid);
    } catch (_) {
      // The room was closed before we got here: the watcher below shows that.
    }
    player.roomId = roomId;
    _sub = rooms.watch(roomId).listen(_onRoom);
    _driftTimer = Timer.periodic(const Duration(seconds: 5), (_) => _apply(force: false));
  }

  void _onRoom(Room? r) {
    if (r == null) {
      _closed = true;
      _room = null;
      if (player.roomId == roomId) player.roomId = null;
      player.stop();
      notifyListeners();
      return;
    }
    _room = r;
    _apply(force: false);
    _scheduleAdvance();
    notifyListeners();
  }

  Future<void> _apply({required bool force}) async {
    final r = _room;
    if (r == null || !_listening) return;
    final track = r.track;
    if (track == null) return;

    final key = '${track.id}|${track.title}|${r.isPlaying}|${r.positionMs}|${r.stateAt?.millisecondsSinceEpoch}';
    final expected = r.positionAt(rooms.serverNow);

    if (!r.isPlaying) {
      if (player.isPlaying && player.isCurrent(track)) await player.pause();
      _appliedKey = key;
      return;
    }
    if (expected >= r.trackLength) return; // waiting for the host to advance

    final sameTrack = player.isCurrent(track);
    final drift = (player.position.value - expected).abs();
    final needsSync = force ||
        key != _appliedKey ||
        !sameTrack ||
        !player.isPlaying ||
        (player.source == PlaybackSource.preview && drift > _tolerance);
    if (!needsSync) return;
    _appliedKey = key;

    final full = r.fullTracks && spotify.isConnected && spotify.isPremium;
    // Previews are only 30s: when the room runs full tracks but this device
    // can't, play the preview from the matching spot within its 30 seconds.
    final at = full ? expected : Duration(milliseconds: expected.inMilliseconds % 30000);
    final prevPrefer = player.preferSpotify;
    player.preferSpotify = full;
    await player.play(track, at: at, allowSpotify: full);
    player.preferSpotify = prevPrefer;
  }

  /// The host's device moves the room to the next track when one ends. If the
  /// host's phone is asleep or offline, any member steps in after a short
  /// grace period, so the room never gets stuck at the end of a song.
  void _scheduleAdvance() {
    _advanceTimer?.cancel();
    final r = _room;
    if (r == null || !r.isPlaying || r.track == null) return;
    final canAdvance = isHost || canControl || r.memberIds.contains(me.uid);
    if (!canAdvance) return;
    final grace = (isHost || canControl) ? _hostGrace : _memberGrace;
    final remaining = r.trackLength - r.positionAt(rooms.serverNow);
    final trackId = r.track!.id;
    final stateAt = r.stateAt;
    _advanceTimer = Timer(remaining.isNegative ? grace : remaining + grace, () {
      rooms
          .next(roomId, ifTrackId: trackId, ifStateAt: stateAt)
          .catchError((Object e) => debugPrint('advance failed: $e'));
    });
  }

  static const _hostGrace = Duration(milliseconds: 400);
  // Must stay above the 3s the security rules require before a member may advance.
  static const _memberGrace = Duration(seconds: 5);

  void setListening(bool on) {
    _listening = on;
    if (!on) {
      player.pause();
    } else {
      _apply(force: true);
    }
    notifyListeners();
  }

  // ── Controls (host, or everyone when DJ mode allows) ──────────────────────

  bool get _hostUsesSpotify => spotify.isConnected && spotify.isPremium && player.preferSpotify;

  Future<void> playNow(Track t) => rooms.play(roomId, t, fullTracks: _hostUsesSpotify);

  Future<void> togglePlay() async {
    final r = _room;
    if (r == null || r.track == null) return;
    await rooms.setPlaying(roomId, playing: !r.isPlaying, position: r.positionAt(rooms.serverNow));
  }

  Future<void> seek(Duration to) async {
    final r = _room;
    if (r == null) return;
    await rooms.seek(roomId, to, r.isPlaying);
  }

  Future<void> skip() => rooms.next(roomId);

  Future<void> enqueue(Track t) async {
    final r = _room;
    if (r == null) return;
    if (r.track == null) {
      await playNow(t);
    } else {
      await rooms.enqueue(roomId, t);
    }
  }

  Future<void> say(String text, {bool reaction = false}) => rooms.say(roomId, me, text, reaction: reaction);

  Future<void> leave() async {
    // Stop following the room first, or the snapshot our own leave triggers
    // would start the music again.
    _listening = false;
    await _sub?.cancel();
    _sub = null;
    _driftTimer?.cancel();
    _advanceTimer?.cancel();
    player.roomId = null;
    await player.stop();
    if (isHost) {
      await rooms.close(roomId);
    } else {
      await rooms.leave(roomId, me.uid).catchError((_) {});
    }
  }

  @override
  void dispose() {
    if (player.roomId == roomId) player.roomId = null;
    _sub?.cancel();
    _advanceTimer?.cancel();
    _driftTimer?.cancel();
    super.dispose();
  }
}
