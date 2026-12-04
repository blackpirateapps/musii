import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../library/domain/entities/music_entities.dart';

enum ListenBrainzItemType {
  track('track', 'recording', 'recordings', 'recording_mbids', 'recording'),
  album(
    'album',
    'release-group',
    'release-groups',
    'release_group_mbids',
    'releasegroup',
  ),
  artist('artist', 'artist', 'artists', 'artist_mbids', 'artist');

  const ListenBrainzItemType(
    this.webPath,
    this.entity,
    this.searchResults,
    this.idsField,
    this.titleField,
  );

  final String webPath;
  final String entity;
  final String searchResults;
  final String idsField;
  final String titleField;

  String get idField => '${entity.replaceAll('-', '_')}_mbid';
}

typedef ListenBrainzQuery = ({
  ListenBrainzItemType type,
  String title,
  String? artist,
  String? release,
});

typedef ListenBrainzStats = ({String mbid, int? listens, int? listeners});

ListenBrainzQuery listenBrainzArtistQuery(String name) => (
  type: ListenBrainzItemType.artist,
  title: name,
  artist: null,
  release: null,
);

Uri listenBrainzSearchUrl(ListenBrainzQuery query) =>
    Uri.https('listenbrainz.org', '/search/', {
      'search_term': [query.title, ?query.artist].join(' ').trim(),
      'search_type': query.type.webPath,
    });

Uri listenBrainzItemUrl(ListenBrainzItemType type, String mbid) =>
    Uri.https('listenbrainz.org', '/${type.webPath}/$mbid/');

Map<String, Object>? listenBrainzPayload(
  Track track, {
  required int durationMs,
  int? listenedAt,
  int? playedMs,
}) {
  final title = track.title.trim();
  final artist = track.artistName?.trim() ?? '';
  final album = track.albumName?.trim() ?? '';
  if (title.isEmpty || artist.isEmpty) return null;

  return {
    'track_metadata': {
      'track_name': title,
      'artist_name': artist,
      if (album.isNotEmpty) 'release_name': album,
      'additional_info': {
        'media_player': 'Musii',
        'submission_client': 'Musii',
        if (durationMs > 0) 'duration_ms': durationMs,
        'duration_played_ms': ?playedMs,
        if (track.trackNumber case final number? when number > 0)
          'tracknumber': number.toString(),
        if (track.youtubeVideoId case final videoId?
            when videoId.isNotEmpty) ...{
          'music_service': 'music.youtube.com',
          'origin_url': Uri.https('music.youtube.com', '/watch', {
            'v': videoId,
          }).toString(),
        },
      },
    },
    'listened_at': ?listenedAt,
  };
}

class ListenBrainzApiFailure implements Exception {
  const ListenBrainzApiFailure(this.status, {this.retryAfter});

  final int status;
  final Duration? retryAfter;

  bool get needsToken => status == 401 || status == 403;
}

class ListenBrainzApi {
  ListenBrainzApi(
    this._client, {
    Duration requestInterval = const Duration(seconds: 1),
  }) : _listenBrainz = _RequestPacer(requestInterval),
       _musicBrainz = _RequestPacer(requestInterval);

  static const _host = 'api.listenbrainz.org';
  static const _userAgent =
      'Musii/1.0 (https://github.com/blackpirateapps/musii)';
  static final _mbidPattern = RegExp(
    r'^[\da-f]{8}(-[\da-f]{4}){3}-[\da-f]{12}$',
    caseSensitive: false,
  );

  final http.Client _client;
  final _RequestPacer _listenBrainz;
  final _RequestPacer _musicBrainz;

  Future<String?> validateToken(String token) async {
    final result = await _request(
      Uri.https(_host, '/1/validate-token'),
      token: token,
    );
    if (result case {'valid': true, 'user_name': final String username}
        when username.isNotEmpty) {
      return username;
    }
    return null;
  }

  Future<bool> submit(
    String token,
    Map<String, Object?> listen, {
    required bool Function() isCurrent,
    bool playingNow = false,
  }) async {
    final result = await _request(
      Uri.https(_host, '/1/submit-listens'),
      token: token,
      body: {
        'listen_type': playingNow ? 'playing_now' : 'single',
        'payload': [listen],
      },
      isCurrent: isCurrent,
    );
    return result != null;
  }

  Future<ListenBrainzStats?> getStats(ListenBrainzQuery query) async {
    final title = query.title.trim();
    final artist = query.artist?.trim() ?? '';
    final type = query.type;
    final isArtist = type == ListenBrainzItemType.artist;
    if (title.isEmpty || (!isArtist && artist.isEmpty)) return null;
    final searchTerms = [
      '${type.titleField}:${_quoted(title)}',
      if (!isArtist) 'artist:${_quoted(artist)}',
    ].join(' AND ');
    final search = await _request(
      Uri.https('musicbrainz.org', '/ws/2/${type.entity}', {
        'query': searchTerms,
        'fmt': 'json',
        'limit': '10',
      }),
    );
    if (search is! Map || search[type.searchResults] is! List) return null;
    final matches = (search[type.searchResults] as List).whereType<Map>().where(
      (entry) {
        final id = entry['id'];
        return id is String &&
            _mbidPattern.hasMatch(id) &&
            (isArtist
                ? entry['name'] is String &&
                      _normalize(entry['name'] as String) == _normalize(title)
                : _matches(entry, title, artist));
      },
    ).toList();
    final release = _normalize(query.release ?? '');
    final onRelease = release.isEmpty
        ? const <Map>[]
        : matches.where((entry) => _hasRelease(entry, release)).toList();
    final candidates = onRelease.isEmpty ? matches : onRelease;
    final ids = candidates.map((entry) => entry['id'] as String).toSet();
    if (ids.isEmpty || (isArtist && ids.length > 1)) return null;

    final popularity = await _request(
      Uri.https(_host, '/1/popularity/${type.entity}'),
      body: {type.idsField: ids.toList()},
    );
    ListenBrainzStats best = (mbid: ids.first, listens: null, listeners: null);
    if (popularity is List) {
      for (final entry in popularity.whereType<Map>()) {
        final id = entry[type.idField];
        if (id is! String || !ids.contains(id)) continue;
        final count = entry['total_listen_count'] as int?;
        if (id == best.mbid || (count ?? -1) > (best.listens ?? -1)) {
          best = (
            mbid: id,
            listens: count,
            listeners: entry['total_user_count'] as int?,
          );
        }
      }
    }
    return best;
  }

  static String _quoted(String value) =>
      '"${value.replaceAll(r'\', r'\\').replaceAll('"', r'\"')}"';

  static String _normalize(String value) =>
      value.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

  static bool _matches(Map entry, String title, String artist) {
    final credits = entry['artist-credit'];
    if (entry['title'] is! String || credits is! List) return false;
    final artistCredit = credits.whereType<Map>().map((credit) {
      return '${credit['name'] ?? ''}${credit['joinphrase'] ?? ''}';
    }).join();
    return _normalize(entry['title'] as String) == _normalize(title) &&
        _normalize(artistCredit) == _normalize(artist);
  }

  static bool _hasRelease(Map entry, String release) {
    final releases = entry['releases'];
    return releases is List &&
        releases.whereType<Map>().any((item) {
          final title = item['title'];
          return title is String && _normalize(title) == release;
        });
  }

  Future<Object?> _request(
    Uri uri, {
    String? token,
    Map<String, Object>? body,
    bool Function()? isCurrent,
  }) {
    final pacer = uri.host == _host ? _listenBrainz : _musicBrainz;
    return pacer.run(() async {
      final request = http.Request(body == null ? 'GET' : 'POST', uri)
        ..followRedirects = false
        ..headers.addAll({
          'User-Agent': _userAgent,
          'Accept': 'application/json',
          if (token != null) 'Authorization': 'Token $token',
          if (body != null) 'Content-Type': 'application/json',
        });
      if (body != null) request.body = jsonEncode(body);
      final response = await _client
          .send(request)
          .then(http.Response.fromStream)
          .timeout(const Duration(seconds: 15));
      final retrySeconds = int.tryParse(
        response.headers['x-ratelimit-reset-in'] ??
            response.headers['retry-after'] ??
            '',
      );
      final retryAfter = retrySeconds != null && retrySeconds > 0
          ? Duration(seconds: retrySeconds)
          : null;
      if (retryAfter != null &&
          (response.statusCode == 429 ||
              response.headers['x-ratelimit-remaining'] == '0')) {
        pacer.defer(retryAfter);
      }
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw ListenBrainzApiFailure(
          response.statusCode,
          retryAfter: retryAfter,
        );
      }
      return jsonDecode(utf8.decode(response.bodyBytes));
    }, isCurrent: isCurrent);
  }
}

class _RequestPacer {
  _RequestPacer(this.interval);

  final Duration interval;
  final _clock = Stopwatch()..start();
  var _nextRequest = Duration.zero;
  Future<void> _previous = Future<void>.value();

  void defer(Duration duration) {
    final next = _clock.elapsed + duration;
    if (next > _nextRequest) _nextRequest = next;
  }

  Future<T?> run<T>(
    Future<T> Function() request, {
    bool Function()? isCurrent,
  }) {
    final result = _previous.then((_) async {
      if (isCurrent?.call() == false) return null;
      final delay = _nextRequest - _clock.elapsed;
      if (delay > Duration.zero) await Future<void>.delayed(delay);
      if (isCurrent?.call() == false) return null;
      defer(interval);
      return request();
    });
    _previous = result.then<void>((_) {}, onError: (Object _) {});
    return result;
  }
}
