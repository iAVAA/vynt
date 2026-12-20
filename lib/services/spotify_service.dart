import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_web_auth_2/flutter_web_auth_2.dart';
import 'package:http/http.dart' as http;

import '../data/music_models.dart';

/// Spotify account link using Authorization Code + PKCE.
///
/// PKCE needs no client secret, so nothing sensitive ships inside the app.
/// Playback control (used to keep listening rooms in sync) requires a Spotify
/// Premium account and the Spotify app running on some device.
class SpotifyService extends ChangeNotifier {
  SpotifyService({FlutterSecureStorage? storage, http.Client? client})
      : _storage = storage ?? const FlutterSecureStorage(),
        _http = client ?? http.Client();

  final FlutterSecureStorage _storage;
  final http.Client _http;

  static const _scopes = [
    'user-read-private',
    'user-read-email',
    'user-read-playback-state',
    'user-modify-playback-state',
    'user-read-currently-playing',
  ];

  String get clientId => dotenv.maybeGet('SPOTIFY_CLIENT_ID') ?? '';
  String get redirectUri => dotenv.maybeGet('SPOTIFY_REDIRECT_URI') ?? 'vynt://spotify-auth';
  bool get isConfigured => clientId.isNotEmpty;

  String? _accessToken;
  String? _refreshToken;
  DateTime? _expiresAt;
  SpotifyProfile? _profile;
  bool _busy = false;
  String? _lastError;

  bool get isConnected => _refreshToken != null;
  bool get busy => _busy;
  SpotifyProfile? get profile => _profile;
  bool get isPremium => _profile?.product == 'premium';
  String? get lastError => _lastError;

  Future<void> restore() async {
    try {
      _refreshToken = await _storage.read(key: 'spotify_refresh');
      _accessToken = await _storage.read(key: 'spotify_access');
      final exp = await _storage.read(key: 'spotify_expires');
      _expiresAt = exp == null ? null : DateTime.tryParse(exp);
      if (isConnected) {
        notifyListeners();
        _profile = await _loadProfile();
        notifyListeners();
      }
    } catch (e) {
      debugPrint('Spotify restore failed: $e');
    }
  }

  // ── Auth ──────────────────────────────────────────────────────────────────

  static String _randomString(int length) {
    const chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~';
    final rnd = Random.secure();
    return List.generate(length, (_) => chars[rnd.nextInt(chars.length)]).join();
  }

  static String _challenge(String verifier) =>
      base64UrlEncode(sha256.convert(ascii.encode(verifier)).bytes).replaceAll('=', '');

  Future<bool> connect() async {
    if (!isConfigured) {
      _lastError = 'Spotify isn’t set up in this build yet.';
      notifyListeners();
      return false;
    }
    _busy = true;
    _lastError = null;
    notifyListeners();
    try {
      final verifier = _randomString(96);
      final state = _randomString(16);
      final authUrl = Uri.https('accounts.spotify.com', '/authorize', {
        'client_id': clientId,
        'response_type': 'code',
        'redirect_uri': redirectUri,
        'code_challenge_method': 'S256',
        'code_challenge': _challenge(verifier),
        'scope': _scopes.join(' '),
        'state': state,
      });
      final result = await FlutterWebAuth2.authenticate(
        url: authUrl.toString(),
        callbackUrlScheme: Uri.parse(redirectUri).scheme,
      );
      final params = Uri.parse(result).queryParameters;
      if (params['state'] != state) throw Exception('State mismatch');
      final code = params['code'];
      if (code == null) throw Exception(params['error'] ?? 'No code returned');

      await _tokenRequest({
        'grant_type': 'authorization_code',
        'code': code,
        'redirect_uri': redirectUri,
        'client_id': clientId,
        'code_verifier': verifier,
      });
      _profile = await _loadProfile();
      return true;
    } catch (e) {
      debugPrint('Spotify connect failed: $e');
      final msg = e.toString();
      _lastError = msg.contains('CANCELED') || msg.contains('canceled')
          ? null
          : 'Couldn’t connect to Spotify. Try again.';
      return false;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<void> disconnect() async {
    _accessToken = null;
    _refreshToken = null;
    _expiresAt = null;
    _profile = null;
    await _storage.delete(key: 'spotify_refresh');
    await _storage.delete(key: 'spotify_access');
    await _storage.delete(key: 'spotify_expires');
    notifyListeners();
  }

  Future<void> _tokenRequest(Map<String, String> body) async {
    final res = await _http.post(
      Uri.https('accounts.spotify.com', '/api/token'),
      headers: {'Content-Type': 'application/x-www-form-urlencoded'},
      body: body,
    );
    if (res.statusCode != 200) {
      throw Exception('Token request failed (${res.statusCode}): ${res.body}');
    }
    final j = jsonDecode(res.body) as Map<String, dynamic>;
    _accessToken = j['access_token'] as String;
    _refreshToken = (j['refresh_token'] as String?) ?? _refreshToken;
    _expiresAt = DateTime.now().add(Duration(seconds: (j['expires_in'] as num).toInt() - 60));
    await _storage.write(key: 'spotify_access', value: _accessToken);
    await _storage.write(key: 'spotify_refresh', value: _refreshToken);
    await _storage.write(key: 'spotify_expires', value: _expiresAt!.toIso8601String());
  }

  Future<String?> _token() async {
    if (_refreshToken == null) return null;
    if (_accessToken != null && _expiresAt != null && DateTime.now().isBefore(_expiresAt!)) {
      return _accessToken;
    }
    try {
      await _tokenRequest({
        'grant_type': 'refresh_token',
        'refresh_token': _refreshToken!,
        'client_id': clientId,
      });
      return _accessToken;
    } catch (e) {
      debugPrint('Spotify refresh failed: $e');
      await disconnect();
      return null;
    }
  }

  Future<http.Response?> _api(String method, String path,
      {Map<String, String>? query, Object? body}) async {
    final token = await _token();
    if (token == null) return null;
    final uri = Uri.https('api.spotify.com', '/v1$path', query);
    final headers = {
      'Authorization': 'Bearer $token',
      if (body != null) 'Content-Type': 'application/json',
    };
    final encoded = body == null ? null : jsonEncode(body);
    return switch (method) {
      'PUT' => _http.put(uri, headers: headers, body: encoded),
      'POST' => _http.post(uri, headers: headers, body: encoded),
      _ => _http.get(uri, headers: headers),
    };
  }

  Future<SpotifyProfile?> _loadProfile() async {
    final res = await _api('GET', '/me');
    if (res == null || res.statusCode != 200) return null;
    return SpotifyProfile.fromJson(jsonDecode(res.body) as Map<String, dynamic>);
  }

  // ── Catalog matching ──────────────────────────────────────────────────────

  final Map<String, String?> _uriCache = {};

  /// Finds the Spotify URI for a track, by ISRC when known, else by name.
  Future<String?> resolveUri(Track t) async {
    if (t.spotifyUri != null) return t.spotifyUri;
    final key = t.isrc ?? '${t.title}|${t.artist}';
    if (_uriCache.containsKey(key)) return _uriCache[key];
    final q = t.isrc != null ? 'isrc:${t.isrc}' : 'track:${t.title} artist:${t.artist}';
    final res = await _api('GET', '/search', query: {'q': q, 'type': 'track', 'limit': '1'});
    String? uri;
    if (res != null && res.statusCode == 200) {
      final items = ((jsonDecode(res.body) as Map)['tracks']?['items'] as List?) ?? const [];
      if (items.isNotEmpty) uri = (items.first as Map)['uri'] as String?;
    }
    return _uriCache[key] = uri;
  }

  // ── Playback ──────────────────────────────────────────────────────────────

  /// Starts [t] at [position] on the user's active Spotify device.
  /// Returns a reason string when it couldn't.
  Future<SpotifyPlayResult> play(Track t, {Duration position = Duration.zero}) async {
    if (!isConnected) return SpotifyPlayResult.notConnected;
    final uri = await resolveUri(t);
    if (uri == null) return SpotifyPlayResult.notFound;
    final res = await _api('PUT', '/me/player/play', body: {
      'uris': [uri],
      'position_ms': position.inMilliseconds,
    });
    if (res == null) return SpotifyPlayResult.notConnected;
    if (res.statusCode == 204 || res.statusCode == 200 || res.statusCode == 202) {
      return SpotifyPlayResult.ok;
    }
    if (res.statusCode == 404) return SpotifyPlayResult.noDevice;
    if (res.statusCode == 403) return SpotifyPlayResult.needsPremium;
    return SpotifyPlayResult.failed;
  }

  Future<void> pause() async => _api('PUT', '/me/player/pause');

  Future<void> seek(Duration position) async =>
      _api('PUT', '/me/player/seek', query: {'position_ms': '${position.inMilliseconds}'});

  /// What the user is playing in Spotify right now (for "now playing").
  Future<SpotifyNowPlaying?> currentlyPlaying() async {
    final res = await _api('GET', '/me/player/currently-playing');
    if (res == null || res.statusCode != 200 || res.body.isEmpty) return null;
    final j = jsonDecode(res.body) as Map<String, dynamic>;
    final item = j['item'] as Map<String, dynamic>?;
    if (item == null) return null;
    final album = item['album'] as Map<String, dynamic>?;
    final images = (album?['images'] as List?) ?? const [];
    return SpotifyNowPlaying(
      isPlaying: j['is_playing'] as bool? ?? false,
      progress: Duration(milliseconds: (j['progress_ms'] as num?)?.toInt() ?? 0),
      track: Track(
        id: '',
        title: item['name'] as String? ?? '',
        artist: ((item['artists'] as List?) ?? const [])
            .map((a) => (a as Map)['name'])
            .join(', '),
        album: album?['name'] as String?,
        coverUrl: images.isNotEmpty ? (images.first as Map)['url'] as String? : null,
        coverSmallUrl: images.length > 1 ? (images[1] as Map)['url'] as String? : null,
        durationMs: (item['duration_ms'] as num?)?.toInt() ?? 0,
        isrc: (item['external_ids'] as Map?)?['isrc'] as String?,
        spotifyUri: item['uri'] as String?,
      ),
    );
  }
}

enum SpotifyPlayResult { ok, notConnected, notFound, noDevice, needsPremium, failed }

extension SpotifyPlayResultText on SpotifyPlayResult {
  String? get message => switch (this) {
        SpotifyPlayResult.ok => null,
        SpotifyPlayResult.notConnected => 'Connect Spotify in Settings to play full tracks.',
        SpotifyPlayResult.notFound => 'This track isn’t on Spotify, so you’ll hear the preview.',
        SpotifyPlayResult.noDevice => 'Open Spotify on this phone, then tap play again.',
        SpotifyPlayResult.needsPremium => 'Full-track sync needs Spotify Premium. Playing the preview.',
        SpotifyPlayResult.failed => 'Spotify didn’t respond. Playing the preview.',
      };
}

class SpotifyProfile {
  const SpotifyProfile({required this.id, required this.displayName, this.product, this.imageUrl});
  final String id;
  final String displayName;
  final String? product;
  final String? imageUrl;

  factory SpotifyProfile.fromJson(Map<String, dynamic> j) {
    final images = (j['images'] as List?) ?? const [];
    return SpotifyProfile(
      id: j['id'] as String? ?? '',
      displayName: (j['display_name'] as String?) ?? (j['id'] as String? ?? 'Spotify user'),
      product: j['product'] as String?,
      imageUrl: images.isNotEmpty ? (images.first as Map)['url'] as String? : null,
    );
  }
}

class SpotifyNowPlaying {
  const SpotifyNowPlaying({required this.isPlaying, required this.progress, required this.track});
  final bool isPlaying;
  final Duration progress;
  final Track track;
}
