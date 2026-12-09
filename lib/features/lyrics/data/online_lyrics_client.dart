import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../../core/error/failures.dart';
import '../../library/domain/entities/music_entities.dart';
import '../../youtube_music/data/youtube_music_client.dart';
import '../domain/entities/lyric_model.dart';

typedef LyricsTrack = ({
  String id,
  String title,
  String artist,
  String album,
  String? videoId,
  int durationMs,
});

LyricsTrack lyricsTrack(Track track) => (
  id: track.id,
  title: track.title.trim(),
  artist: (track.artistName ?? '')
      .replaceFirst(RegExp(r'\s+-\s+Topic$', caseSensitive: false), '')
      .trim(),
  album: track.albumName?.trim() ?? '',
  videoId: track.youtubeVideoId,
  durationMs: track.durationMs,
);

List<LyricSource> onlineLyricSources(
  LyricsTrack track, {
  required bool supportsYouTube,
}) => [
  if (track.title.isNotEmpty && track.artist.isNotEmpty) LyricSource.lrclib,
  if (supportsYouTube && (track.videoId?.isNotEmpty ?? false))
    LyricSource.youtubeMusic,
  if (track.title.isNotEmpty && track.artist.isNotEmpty) ...[
    LyricSource.netease,
    LyricSource.qqMusic,
  ],
];

class OnlineLyricsClient {
  OnlineLyricsClient(this._http, this._youtube);

  static const _timeout = Duration(seconds: 8);
  static const _userAgent = 'Musii (https://github.com/blackpirateapps/musii)';
  static const _neteaseReferer = 'https://music.163.com/';
  static const _qqReferer = 'https://y.qq.com/portal/player.html';
  static const _qqWebHeaders = {
    'Accept-Encoding': 'identity',
    'Accept-Language': 'zh-CN,zh;q=0.9',
    'User-Agent':
        'Mozilla/5.0 (Windows NT 10.0; Win64; x64) '
        'AppleWebKit/537.36 Chrome/131.0.0.0 Safari/537.36',
  };

  final http.Client _http;
  final YouTubeMusicClient _youtube;

  Future<String?> fetch(
    LyricsTrack track,
    LyricSource source, {
    required int durationMs,
  }) => switch (source) {
    LyricSource.lrclib => _lrclib(track, durationMs),
    LyricSource.youtubeMusic => _youtube.getLyrics(track.videoId!),
    LyricSource.netease => _netease(track, durationMs),
    LyricSource.qqMusic => _qqMusic(track, durationMs),
    _ => throw ArgumentError.value(source, 'source'),
  };

  Future<String?> _lrclib(LyricsTrack track, int durationMs) async {
    final seconds = (durationMs / 1000).round();
    final params = {'track_name': track.title, 'artist_name': track.artist};
    final exact = await _get(
      Uri.https('lrclib.net', '/api/get', {
        ...params,
        if (track.album.isNotEmpty) 'album_name': track.album,
        if (seconds >= 1 && seconds <= 3600) 'duration': '$seconds',
      }),
      missingOn404: true,
    );
    if (exact case final Map result) return _lrclibText(result);
    if (exact != null) throw const FormatException('Invalid LRCLIB response');

    final search = await _get(Uri.https('lrclib.net', '/api/search', params));
    if (search is! List) throw const FormatException('Invalid LRCLIB search');
    final results = search.whereType<Map>().map(
      (song) => (
        title: song['trackName'],
        artists: [song['artistName']],
        album: song['albumName'],
        durationMs: _milliseconds(song['duration'], 1000),
        value: song,
      ),
    );
    for (final result in _matches(track, durationMs, results)) {
      final text = _lrclibText(result);
      if (text != null) return text;
    }
    return null;
  }

  String? _lrclibText(Map result) =>
      _text(result['syncedLyrics']) ??
      _text(result['plainLyrics']) ??
      (result['instrumental'] == true ? '♪ Instrumental' : null);

  Future<String?> _netease(LyricsTrack track, int durationMs) async {
    const host = 'music.163.com';
    final search = _object(
      await _get(
        Uri.https(host, '/api/cloudsearch/pc', {
          's': '${track.title} ${track.artist}',
          'type': '1',
          'limit': '8',
          'offset': '0',
        }),
        referer: _neteaseReferer,
      ),
    );
    _checkCode(search, 200, 'NetEase');
    final results = _object(search['result']);
    final songs = _songs(
      results['songs'],
      hasNoResults: results['songCount'] == 0,
    );
    final matches = _matches(
      track,
      durationMs,
      songs.map(
        (song) => (
          title: song['name'],
          artists: _artistNames(song['ar']),
          album: _optionalObject(song['al'])?['name'],
          durationMs: _milliseconds(song['dt'], 1),
          value: song['id'],
        ),
      ),
    );
    for (final id in matches.whereType<int>().take(2)) {
      final result = _object(
        await _get(
          Uri.https(host, '/api/song/lyric', {'id': '$id', 'lv': '1'}),
          referer: _neteaseReferer,
        ),
      );
      _checkCode(result, 200, 'NetEase');
      final text = _text(_optionalObject(result['lrc'])?['lyric']);
      if (text != null) return text;
      if (result['nolyric'] == true) return '♪ Instrumental';
    }
    return null;
  }

  Future<String?> _qqMusic(LyricsTrack track, int durationMs) async {
    final request = {
      'comm': {'ct': 11, 'cv': 1003006, 'v': 1003006},
      'req_1': {
        'module': 'music.search.SearchCgiService',
        'method': 'DoSearchForQQMusicDesktop',
        'param': {
          'query': '${track.artist} ${track.title}',
          'num_per_page': 5,
          'page_num': 1,
          'search_type': 0,
        },
      },
    };
    final response = await _qqRequest(
      primaryHost: 'u.y.qq.com',
      fallbackHost: 'u6.y.qq.com',
      path: '/cgi-bin/musicu.fcg',
      params: {'format': 'json', 'data': jsonEncode(request)},
      referer: 'https://y.qq.com/',
      envelope: 'req_1',
    );
    final data = _object(response['data']);
    final body = _object(data['body']);
    final songList = _object(body['song']);
    final matches = _matches(
      track,
      durationMs,
      _songs(songList['list']).map(
        (song) => (
          title: song['title'] ?? song['name'],
          artists: _artistNames(song['singer']),
          album: _optionalObject(song['album'])?['name'],
          durationMs: _milliseconds(song['interval'], 1000),
          value: song['mid'],
        ),
      ),
    );
    for (final mid in matches.whereType<String>().take(2)) {
      final result = await _qqRequest(
        primaryHost: 'c.y.qq.com',
        fallbackHost: 'i.y.qq.com',
        path: '/lyric/fcgi-bin/fcg_query_lyric_new.fcg',
        params: {'songmid': mid, 'format': 'json', 'nobase64': '1'},
        referer: _qqReferer,
      );
      final text = _text(result['lyric']);
      if (text != null) return _decodeLyricEntities(text);
    }
    return null;
  }

  Future<Map> _qqRequest({
    required String primaryHost,
    required String fallbackHost,
    required String path,
    required Map<String, String> params,
    required String referer,
    String? envelope,
  }) async {
    Future<Map> fetch(String host) async {
      final response = _object(
        await _get(
          Uri.https(host, path, params),
          referer: referer,
          headers: _qqWebHeaders,
        ),
      );
      _checkCode(response, 0, 'QQ Music');
      if (envelope == null) return response;
      final nested = _object(response[envelope]);
      _checkCode(nested, 0, 'QQ Music');
      return nested;
    }

    // Both QQ hosts serve the same request. Treat rejection as retryable if neither responds.
    try {
      return await fetch(primaryHost);
    } catch (error) {
      if (error is! Exception && error is! NetworkFailure) rethrow;
      return fetch(fallbackHost);
    }
  }

  Future<Object?> _get(
    Uri uri, {
    String? referer,
    Map<String, String> headers = const {},
    bool missingOn404 = false,
  }) async {
    final response = await _http
        .get(
          uri,
          headers: {
            'User-Agent': _userAgent,
            'Accept': 'application/json',
            'Referer': ?referer,
            ...headers,
          },
        )
        .timeout(_timeout);
    if (missingOn404 && response.statusCode == 404) return null;
    if (response.statusCode != 200) {
      throw NetworkFailure(
        'Lyrics request failed (HTTP ${response.statusCode}).',
      );
    }
    return jsonDecode(utf8.decode(response.bodyBytes));
  }

  static void _checkCode(Map json, int expected, String provider) {
    if (json['code'] != expected) {
      throw NetworkFailure('$provider lyrics request failed.');
    }
  }

  static Map _object(Object? value) =>
      _optionalObject(value) ??
      (throw const FormatException('Invalid lyrics response'));

  static Map? _optionalObject(Object? value) => value is Map ? value : null;

  static Iterable<Map> _songs(Object? value, {bool hasNoResults = false}) {
    if (value is List) return value.whereType<Map>();
    if (hasNoResults) return const [];
    throw const FormatException('Invalid lyrics search results');
  }

  static Iterable<Object?> _artistNames(Object? value) => value is List
      ? value.whereType<Map>().map((artist) => artist['name'])
      : const [];

  static String? _text(Object? value) =>
      value is String && value.trim().isNotEmpty ? value : null;

  static int _milliseconds(Object? value, int multiplier) =>
      value is num ? (value * multiplier).round() : 0;

  static final _nonLettersOrNumbers = RegExp(r'[^\p{L}\p{N}]', unicode: true);
  static final _artistSeparator = RegExp(
    r'\s+(?:feat\.?|ft\.?)\s+|[,/&、]',
    caseSensitive: false,
  );

  static String _matchKey(Object? value) => value is String
      ? value.toLowerCase().replaceAll(_nonLettersOrNumbers, '')
      : '';

  static Iterable<T> _matches<T>(
    LyricsTrack track,
    int durationMs,
    Iterable<
      ({
        Object? title,
        Iterable<Object?> artists,
        Object? album,
        int durationMs,
        T value,
      })
    >
    candidates,
  ) {
    final title = _matchKey(track.title);
    final artist = _matchKey(track.artist);
    final leadArtist = _matchKey(track.artist.split(_artistSeparator).first);
    final album = _matchKey(track.album);
    final matches = <({T value, int rank})>[];
    for (final candidate in candidates) {
      if (title.isEmpty || _matchKey(candidate.title) != title) continue;
      final artists = candidate.artists.map(_matchKey).toList();
      if (artist.isEmpty ||
          !(artists.contains(artist) ||
              artists.join() == artist ||
              (leadArtist.isNotEmpty && artists.contains(leadArtist)))) {
        continue;
      }
      final compareDuration = durationMs > 0 && candidate.durationMs > 0;
      final difference = (candidate.durationMs - durationMs).abs();
      if (compareDuration && difference > 8000) continue;
      final sameAlbum = album.isNotEmpty && _matchKey(candidate.album) == album;
      matches.add((
        value: candidate.value,
        rank: (sameAlbum ? 0 : 10000) + (compareDuration ? difference : 9000),
      ));
    }
    matches.sort((a, b) => a.rank.compareTo(b.rank));
    return matches.map((match) => match.value);
  }

  static final _lyricEntity = RegExp(
    r'&(#x[0-9a-f]+|#[0-9]+|amp|apos|quot|lt|gt|nbsp);',
    caseSensitive: false,
  );

  static String _decodeLyricEntities(String text) =>
      text.replaceAllMapped(_lyricEntity, (match) {
        final entity = match[1]!.toLowerCase();
        final codePoint = entity.startsWith('#x')
            ? int.tryParse(entity.substring(2), radix: 16)
            : entity.startsWith('#')
            ? int.tryParse(entity.substring(1))
            : null;
        if (codePoint != null && codePoint >= 0 && codePoint <= 0x10ffff) {
          return String.fromCharCode(codePoint);
        }
        return switch (entity) {
          'amp' => '&',
          'apos' => "'",
          'quot' => '"',
          'lt' => '<',
          'gt' => '>',
          'nbsp' => ' ',
          _ => match[0]!,
        };
      });
}
