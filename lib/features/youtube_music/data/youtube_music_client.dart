import 'dart:async';

import 'package:flutter/services.dart';

import '../../../core/error/failures.dart';
import '../domain/youtube_audio_stream.dart';
import '../domain/youtube_music_collection.dart';
import '../domain/youtube_music_explore.dart';

export '../domain/youtube_audio_stream.dart';

typedef YouTubeTrackInfo = ({
  String videoId,
  String title,
  String? artist,
  String? albumName,
  int durationMs,
  bool? explicit,
  String? artworkUrl,
});

enum YouTubeDiscoveryFeed { charts, explore, home }

typedef YouTubePlaybackTracking = ({
  String playback,
  String watchtime,
  String? atr,
});

typedef YouTubeWatchRange = ({int startMs, int endMs});

typedef YouTubeDiscoveryPage = ({
  List<({YouTubeHomeShelf shelf, Map<String, int> ranks, String? nextPage})>
  shelves,
  String? nextPage,
});

typedef YouTubeHomeShelf = ({
  String title,
  List<YouTubeTrackInfo> tracks,
  List<YouTubeMusicCollection> collections,
});
typedef YouTubeSongPage = ({List<YouTubeTrackInfo> tracks, String? nextPage});
typedef YouTubeCollectionSearchPage = ({
  List<YouTubeMusicCollection> collections,
  String? nextPage,
});
typedef YouTubeBrowsePage = ({
  List<YouTubeHomeShelf> sections,
  String? nextPage,
});
typedef YouTubeAlbumHeader = ({
  String? title,
  String? artist,
  String? artistId,
  String? artworkUrl,
  int? year,
  String? canonicalBrowseId,
  String? playlistId,
});

class YouTubeMusicClient {
  const YouTubeMusicClient([
    this._channel = const MethodChannel('musii/youtube_music'),
  ]);

  final MethodChannel _channel;
  static final _videoId = RegExp(r'^[A-Za-z0-9_-]{11}$');
  static final _browseId = RegExp(r'^(?:UC|VL|MPRE)[A-Za-z0-9_-]{2,180}$');

  Future<YouTubeTrackInfo> getTrack(String videoId) async {
    final response = await _request('getTrack', {'videoId': videoId});
    final track = _trackInfo(response, videoId);
    if (track == null) {
      throw const PlaybackFailure('The YouTube track details are unavailable.');
    }
    return track;
  }

  Future<({String name, String cookie, String? photoUrl})?> signIn() async {
    final response = await _request('signIn', const {}, timeout: null);
    if (response.isEmpty) return null;
    final cookie = response['cookie'];
    final name = response['name'];
    if (cookie is! String ||
        cookie.trim().isEmpty ||
        name is! String ||
        name.trim().isEmpty) {
      throw const AuthenticationFailure(
        'Could not verify the YouTube Music account.',
      );
    }
    return (
      name: name,
      cookie: cookie,
      photoUrl: _httpsUri(response['photoUrl'])?.toString(),
    );
  }

  Future<String?> getAccountPhoto(String cookie) async {
    final response = await _request('getAccountProfile', {'cookie': cookie});
    return _httpsUri(response['photoUrl'])?.toString();
  }

  Future<YouTubePlaybackTracking?> getPlaybackTracking(
    String videoId,
    String nonce,
    String cookie,
  ) async {
    final result = await _request('getPlaybackTracking', {
      'videoId': videoId,
      'nonce': nonce,
      'cookie': cookie,
    });
    final playback = _nonEmptyText(result['playback']);
    final watchtime = _nonEmptyText(result['watchtime']);
    if (playback == null || watchtime == null) return null;
    return (
      playback: playback,
      watchtime: watchtime,
      atr: _nonEmptyText(result['atr']),
    );
  }

  Future<void> reportPlayback(
    String url,
    String kind,
    String nonce,
    String cookie, {
    List<YouTubeWatchRange> ranges = const [],
  }) async {
    String seconds(int ms) => (ms / 1000).toStringAsFixed(3);
    await _request('reportPlayback', {
      'url': url,
      'kind': kind,
      'nonce': nonce,
      'cookie': cookie,
      if (ranges.isNotEmpty) ...{
        'start': ranges.map((range) => seconds(range.startMs)).join(','),
        'end': ranges.map((range) => seconds(range.endMs)).join(','),
      },
    });
  }

  Future<YouTubeDiscoveryPage> getHome(
    YouTubeDiscoveryFeed feed,
    String region, {
    String? nextPage,
  }) async {
    final response = await _request('getHome', {
      'feed': feed.name,
      'region': region,
      'nextPage': ?nextPage,
    });
    final sections = response['sections'];
    return (
      shelves: [
        if (sections is List)
          for (final section in sections.whereType<Map>())
            (
              shelf: _section(section),
              ranks: feed == YouTubeDiscoveryFeed.charts
                  ? _chartRanks(section['tracks'])
                  : const <String, int>{},
              nextPage: section['nextPage'] as String?,
            ),
      ],
      nextPage: response['nextPage'] as String?,
    );
  }

  Future<YouTubeExplorePage<YouTubeTrackInfo>> getExplore(
    YouTubeExploreFeed feed,
    String region, {
    String? params,
    String? cookie,
  }) async {
    final response = await _request('getExplore', {
      'feed': feed.name,
      'region': region,
      'params': ?params,
      'cookie': ?cookie,
    });
    final sections = response['sections'];
    final regions = response['regions'];
    return (
      sections: [
        if (sections is List)
          for (final section in sections.whereType<Map>())
            (
              title: _nonEmptyText(section['title']) ?? '',
              browseId: _nonEmptyText(section['browseId']),
              tracks: _tracks(section['tracks']),
              collections: _collections(section['collections']),
              moods: _moodLinks(section['moods']),
              ranks: {
                ..._chartRanks(section['tracks']),
                ..._chartRanks(section['collections'], idKey: 'browseId'),
              },
            ),
      ],
      regions: [
        if (regions is List)
          for (final region in regions.whereType<Map>())
            if (region['code'] case final String code
                when RegExp(r'^[A-Z]{2}$').hasMatch(code))
              if (_nonEmptyText(region['name']) case final String name)
                (code: code, name: name),
      ],
    );
  }

  List<YouTubeMood> _moodLinks(Object? items) => [
    if (items is List)
      for (final item in items.whereType<Map>())
        if (_nonEmptyText(item['title']) case final String title)
          if (_nonEmptyText(item['params']) case final String params)
            (title: title, params: params),
  ];

  Map<String, int> _chartRanks(Object? tracks, {String idKey = 'videoId'}) {
    final ranks = <String, int>{};
    if (tracks is List) {
      for (final track in tracks.whereType<Map>()) {
        if (track[idKey] case final String id) {
          if (track['rank'] case final int rank when rank > 0) {
            ranks.putIfAbsent(id, () => rank);
          }
        }
      }
    }
    return ranks;
  }

  Future<YouTubeBrowsePage> getCollection(
    String browseId, {
    String? cookie,
    String? nextPage,
  }) => _getBrowsePage('getCollection', {
    'browseId': browseId,
    'cookie': ?cookie,
    'nextPage': ?nextPage,
  });

  Future<({YouTubeBrowsePage page, YouTubeAlbumHeader? header})> getAlbum(
    String browseId, {
    String? cookie,
    String? nextPage,
  }) async {
    final response = await _request('getCollection', {
      'browseId': browseId,
      'cookie': ?cookie,
      'nextPage': ?nextPage,
    });
    final header = response['albumHeader'];
    return (
      page: _browsePage(response),
      header: header is Map ? _albumHeader(header) : null,
    );
  }

  YouTubeAlbumHeader _albumHeader(Map<Object?, Object?> data) {
    final uri = _httpsUri(data['canonicalUrl']);
    final segments = uri?.pathSegments;
    final canonicalBrowseId =
        uri?.host == 'music.youtube.com' &&
            segments != null &&
            segments.length == 2 &&
            segments.first == 'browse' &&
            RegExp(r'^MPRE[A-Za-z0-9_-]+$').hasMatch(segments.last)
        ? segments.last
        : null;
    final playlistId =
        _nonEmptyText(data['playlistId']) ??
        (uri?.host == 'music.youtube.com'
            ? uri?.queryParameters['list']
            : null);
    return (
      title: _nonEmptyText(data['title']),
      artist: _nonEmptyText(data['artist']),
      artistId: _nonEmptyText(data['artistId']),
      artworkUrl: _httpsUri(data['artworkUrl'])?.toString(),
      year: _positiveInt(data['year']),
      canonicalBrowseId: canonicalBrowseId,
      playlistId: playlistId?.startsWith('OLAK5uy_') == true
          ? playlistId
          : null,
    );
  }

  Future<void> setSongLiked(
    String videoId, {
    required bool liked,
    required String cookie,
  }) async {
    try {
      await _request('setSongLiked', {
        'videoId': videoId,
        'liked': liked,
        'cookie': cookie,
      });
    } on PlaybackFailure {
      throw const NetworkFailure(
        'Could not sync this song with YouTube Music.',
      );
    }
  }

  Future<String> createPrivatePlaylist(
    String title, {
    required String cookie,
    String? description,
    String? videoId,
    List<String> videoIds = const [],
  }) async {
    try {
      final response = await _request('createPrivatePlaylist', {
        'title': title,
        'description': ?description,
        'videoId': ?videoId,
        if (videoIds.isNotEmpty) 'videoIds': videoIds,
        'cookie': cookie,
      });
      final id = response['playlistId'];
      if (id is String && _playlistId.hasMatch(id)) return id;
      throw const PlaybackFailure('Missing YouTube Music playlist ID.');
    } on PlaybackFailure {
      throw const NetworkFailure(
        'Could not create the YouTube Music playlist.',
      );
    }
  }

  Future<void> addToPlaylist(
    String playlistId,
    String videoId, {
    required String cookie,
  }) async {
    try {
      await _request('addToPlaylist', {
        'playlistId': playlistId,
        'videoId': videoId,
        'cookie': cookie,
      });
    } on PlaybackFailure {
      throw const NetworkFailure('Could not add this song on YouTube Music.');
    }
  }

  static final _playlistId = RegExp(r'^[A-Za-z0-9_-]{2,180}$');

  Future<void> setCollectionInLibrary(
    YouTubeMusicCollection collection, {
    required bool saved,
    required String cookie,
    String? albumPlaylistId,
  }) async {
    try {
      await _request('setCollectionInLibrary', {
        'kind': collection.category.name,
        'browseId': collection.browseId,
        'albumPlaylistId': ?albumPlaylistId,
        'saved': saved,
        'cookie': cookie,
      });
    } on PlaybackFailure {
      throw const NetworkFailure(
        'Could not sync this collection with YouTube Music.',
      );
    }
  }

  Future<YouTubeBrowsePage> getLibrary(
    YouTubeMusicCategory category,
    String cookie, {
    String? nextPage,
  }) => _getBrowsePage('getLibrary', {
    'kind': category.name,
    'cookie': cookie,
    'nextPage': ?nextPage,
  });

  Future<YouTubeBrowsePage> getMixes(String cookie, {String? nextPage}) =>
      _getBrowsePage('getMixes', {'cookie': cookie, 'nextPage': ?nextPage});

  Future<YouTubeBrowsePage> getCommunityPlaylists(
    String cookie,
    String region, {
    String? nextPage,
  }) => _getBrowsePage('getCommunityPlaylists', {
    'cookie': cookie,
    'region': region,
    'nextPage': ?nextPage,
  });

  Future<YouTubeBrowsePage> _getBrowsePage(
    String method,
    Map<String, String> arguments,
  ) async => _browsePage(await _request(method, arguments));

  YouTubeBrowsePage _browsePage(Map<String, Object?> response) => (
    sections: _sections(response['sections']),
    nextPage: response['nextPage'] as String?,
  );

  Future<YouTubeCollectionSearchPage> searchCollections(
    String query,
    YouTubeMusicCategory category, {
    String? nextPage,
  }) async {
    final response = await _request('searchCollections', {
      'query': query,
      'kind': category.name,
      'nextPage': ?nextPage,
    });
    return (
      collections: _collections(response['collections']),
      nextPage: response['nextPage'] as String?,
    );
  }

  Future<String?> getLyrics(String videoId) async {
    final response = await _request('getLyrics', {'videoId': videoId});
    return response['lyrics'] as String?;
  }

  Future<List<YouTubeMusicCollection>> getTrackCollections(
    String videoId,
  ) async {
    final response = await _request('getTrackCollections', {
      'videoId': videoId,
    }, timeout: const Duration(seconds: 8));
    return _collections(response['collections']);
  }

  List<YouTubeHomeShelf> _sections(Object? sections) {
    if (sections is! List) return [];
    return sections
        .whereType<Map>()
        .map(_section)
        .where(
          (section) =>
              section.tracks.isNotEmpty || section.collections.isNotEmpty,
        )
        .toList();
  }

  YouTubeHomeShelf _section(Map section) => (
    title: section['title'] is String ? section['title'] as String : '',
    tracks: _tracks(section['tracks']),
    collections: _collections(section['collections']),
  );

  List<YouTubeMusicCollection> _collections(Object? items) {
    if (items is! List) return [];
    return items
        .whereType<Map>()
        .map((item) {
          final browseId = item['browseId'];
          final title = item['title'];
          final category = YouTubeMusicCategory.values
              .where((kind) => kind.name == item['kind'])
              .firstOrNull;
          if (browseId is! String ||
              !_browseId.hasMatch(browseId) ||
              title is! String ||
              title.trim().isEmpty ||
              category == null ||
              category == YouTubeMusicCategory.songs) {
            return null;
          }
          final subtitle = item['subtitle'];
          return (
            browseId: browseId,
            category: category,
            title: title,
            subtitle: subtitle is String && subtitle.isNotEmpty
                ? subtitle
                : null,
            artworkUrl: _httpsUri(item['artworkUrl'])?.toString(),
          );
        })
        .nonNulls
        .toList();
  }

  Future<YouTubeSongPage> searchSongs(
    String query, {
    String? nextPage,
    bool importEligibleOnly = false,
  }) async {
    if (query.trim().isEmpty) {
      return (tracks: const <YouTubeTrackInfo>[], nextPage: null);
    }
    final response = await _request('searchSongs', {
      'query': query,
      'nextPage': ?nextPage,
      if (importEligibleOnly) 'importEligibleOnly': true,
    });
    return (
      tracks: _tracks(response['tracks']),
      nextPage: response['nextPage'] as String?,
    );
  }

  Future<YouTubeAudioStream> resolveAudio(String videoId) async {
    final response = await _request('resolveAudio', {'videoId': videoId});
    final uri = _httpsUri(response['url']);
    if (uri == null) {
      throw const PlaybackFailure('The YouTube audio stream is unavailable.');
    }
    return (
      uri: uri,
      format: _nonEmptyText(response['format']),
      bitrate: _positiveInt(response['bitrate']),
      sampleRate: _positiveInt(response['sampleRate']),
      channels: _positiveInt(response['channels']),
      fileSize: _positiveInt(response['fileSize']),
    );
  }

  Future<Map<String, String>> getAlbumNames(List<String> videoIds) async {
    final response = await _request('getAlbumNames', {
      'videoIds': videoIds,
    }, timeout: const Duration(seconds: 4));
    return {for (final id in videoIds) id: ?_nonEmptyText(response[id])};
  }

  Future<Map<String, int>> getTrackDurations(List<String> videoIds) async {
    final response = await _request('getTrackDurations', {
      'videoIds': videoIds,
    }, timeout: const Duration(seconds: 12));
    return {
      for (final id in videoIds)
        if (_positiveInt(response[id]) case final duration?
            when duration <= 7200000)
          id: duration,
    };
  }

  List<YouTubeTrackInfo> _tracks(Object? items) {
    if (items is! List) return [];
    return items
        .whereType<Map>()
        .map((data) {
          final videoId = data['videoId'];
          return videoId is String ? _trackInfo(data, videoId) : null;
        })
        .nonNulls
        .toList();
  }

  YouTubeTrackInfo? _trackInfo(Map<Object?, Object?> data, String videoId) {
    final title = data['title'];
    if (!_videoId.hasMatch(videoId) ||
        title is! String ||
        title.trim().isEmpty) {
      return null;
    }
    return (
      videoId: videoId,
      title: title,
      artist: _nonEmptyText(data['artist']),
      albumName: _nonEmptyText(data['albumName']),
      durationMs: _positiveInt(data['durationMs']) ?? 0,
      explicit: data['explicit'] is bool ? data['explicit'] as bool : null,
      artworkUrl: _httpsUri(data['artworkUrl'])?.toString(),
    );
  }

  String? _nonEmptyText(Object? value) =>
      value is String && value.trim().isNotEmpty ? value.trim() : null;

  int? _positiveInt(Object? value) => value is int && value > 0 ? value : null;

  Future<Map<String, Object?>> _request(
    String method,
    Map<String, Object> arguments, {
    Duration? timeout = const Duration(seconds: 30),
  }) async {
    try {
      final pending = _channel.invokeMapMethod<String, Object?>(
        method,
        arguments,
      );
      final response = await (timeout == null
          ? pending
          : pending.timeout(timeout));
      if (response != null) return response;
      throw const PlaybackFailure('YouTube Music returned no data.');
    } on MissingPluginException {
      throw const PlaybackFailure('YouTube Music requires Android.');
    } on TimeoutException {
      throw const NetworkFailure('YouTube Music timed out. Try again.');
    } on PlatformException catch (error) {
      throw switch (error.code) {
        'sign_in' => const AuthenticationFailure(
          'Could not complete Google sign-in. Try again.',
        ),
        'authentication' => const AuthenticationFailure(
          'Sign in again to access your YouTube Music account.',
        ),
        'unavailable' => const PlaybackFailure(
          'This YouTube track is unavailable for playback.',
        ),
        'network' => const NetworkFailure(
          'Could not reach YouTube Music. Check your connection and try again.',
        ),
        _ => const PlaybackFailure('Could not load YouTube Music. Try again.'),
      };
    }
  }

  Uri? _httpsUri(Object? value) {
    final uri = value is String ? Uri.tryParse(value) : null;
    return uri != null && uri.scheme == 'https' && uri.host.isNotEmpty
        ? uri
        : null;
  }
}
