import 'dart:convert';

import 'package:http/http.dart' as http;

import 'music_models.dart';

/// Thin client for the public Deezer API: charts, search, albums and artists,
/// with 30-second previews. It needs no key and no backend, so browsing music
/// costs nothing on Firebase.
class MusicCatalog {
  MusicCatalog({http.Client? client, this.baseUrl = 'https://api.deezer.com'})
      : _client = client ?? http.Client();

  final http.Client _client;
  final String baseUrl;
  final Map<String, _CacheEntry> _cache = {};
  static const _ttl = Duration(minutes: 10);

  Future<Map<String, dynamic>> _get(String path, {Map<String, String>? query}) async {
    final uri = Uri.parse('$baseUrl$path').replace(queryParameters: query);
    final key = uri.toString();
    final hit = _cache[key];
    if (hit != null && DateTime.now().difference(hit.at) < _ttl) return hit.data;

    final res = await _client.get(uri).timeout(const Duration(seconds: 12));
    if (res.statusCode != 200) {
      throw CatalogException('Music service returned ${res.statusCode}');
    }
    final data = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
    final error = data['error'];
    if (error is Map) {
      throw CatalogException(error['message']?.toString() ?? 'Music service error');
    }
    _cache[key] = _CacheEntry(data);
    if (_cache.length > 200) _cache.remove(_cache.keys.first);
    return data;
  }

  List<Map<String, dynamic>> _list(Map<String, dynamic> j) =>
      ((j['data'] as List?) ?? const []).cast<Map<String, dynamic>>();

  Future<List<Track>> topTracks({int limit = 30}) async =>
      _list(await _get('/chart/0/tracks', query: {'limit': '$limit'}))
          .map(Track.fromDeezer)
          .toList();

  Future<List<Album>> topAlbums({int limit = 20}) async =>
      _list(await _get('/chart/0/albums', query: {'limit': '$limit'}))
          .map(Album.fromDeezer)
          .toList();

  Future<List<Artist>> topArtists({int limit = 20}) async =>
      _list(await _get('/chart/0/artists', query: {'limit': '$limit'}))
          .map(Artist.fromDeezer)
          .toList();

  Future<List<Track>> searchTracks(String q, {int limit = 25}) async {
    if (q.trim().isEmpty) return const [];
    return _list(await _get('/search/track', query: {'q': q.trim(), 'limit': '$limit'}))
        .map(Track.fromDeezer)
        .toList();
  }

  Future<List<Album>> searchAlbums(String q, {int limit = 20}) async {
    if (q.trim().isEmpty) return const [];
    return _list(await _get('/search/album', query: {'q': q.trim(), 'limit': '$limit'}))
        .map(Album.fromDeezer)
        .toList();
  }

  Future<List<Artist>> searchArtists(String q, {int limit = 12}) async {
    if (q.trim().isEmpty) return const [];
    return _list(await _get('/search/artist', query: {'q': q.trim(), 'limit': '$limit'}))
        .map(Artist.fromDeezer)
        .toList();
  }

  Future<Album> album(String id) async => Album.fromDeezer(await _get('/album/$id'));

  Future<Artist> artist(String id) async => Artist.fromDeezer(await _get('/artist/$id'));

  Future<List<Track>> artistTopTracks(String id, {int limit = 10}) async =>
      _list(await _get('/artist/$id/top', query: {'limit': '$limit'}))
          .map(Track.fromDeezer)
          .toList();

  Future<List<Album>> artistAlbums(String id, {int limit = 25}) async =>
      _list(await _get('/artist/$id/albums', query: {'limit': '$limit'}))
          .map(Album.fromDeezer)
          .toList();

  /// Full track details, including a fresh preview link and the ISRC used to
  /// match the same recording on Spotify.
  Future<Track> track(String id) async {
    final uri = '/track/$id';
    _cache.remove(Uri.parse('$baseUrl$uri').toString()); // previews expire
    return Track.fromDeezer(await _get(uri));
  }
}

class CatalogException implements Exception {
  CatalogException(this.message);
  final String message;
  @override
  String toString() => message;
}

class _CacheEntry {
  _CacheEntry(this.data) : at = DateTime.now();
  final Map<String, dynamic> data;
  final DateTime at;
}
