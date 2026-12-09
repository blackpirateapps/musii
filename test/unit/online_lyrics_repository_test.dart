import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:musii/core/database/app_database.dart';
import 'package:musii/features/library/domain/entities/music_entities.dart';
import 'package:musii/features/lyrics/data/online_lyrics_client.dart';
import 'package:musii/features/lyrics/data/repositories/online_lyrics_repository.dart';
import 'package:musii/features/lyrics/domain/entities/lyric_model.dart';
import 'package:musii/features/youtube_music/data/youtube_music_client.dart';

final _track = lyricsTrack(
  const Track(
    id: 'youtube_exampleSong',
    sourceId: 'youtube',
    youtubeVideoId: 'exampleSong',
    title: 'Example Song',
    normalizedTitle: 'example song',
    artistName: 'Example Artist - Topic',
    durationMs: 190000,
  ),
);

http.Response _json(Object payload, [int status = 200]) => http.Response(
  jsonEncode(payload),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('musii/youtube_music_lyrics_test');
  const youtube = YouTubeMusicClient(channel);
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  late AppDatabase db;
  setUp(() => db = AppDatabase(NativeDatabase.memory()));
  tearDown(() async {
    messenger.setMockMethodCallHandler(channel, null);
    await db.close();
  });

  OnlineLyricsRepository repository(MockClientHandler handler) =>
      OnlineLyricsRepository(
        db,
        OnlineLyricsClient(MockClient(handler), youtube),
      );

  test('coalesces LRCLIB requests and stores synced and plain sources independently', () async {
    var requests = 0;
    final repo = repository((request) async {
      requests++;
      expect(request.url.host, 'lrclib.net');
      expect(request.url.queryParameters['artist_name'], 'Example Artist');
      expect(request.url.queryParameters['duration'], '200');
      return _json({
        'syncedLyrics': '[00:02.00]A timed line',
        'plainLyrics': 'An unused plain line',
      });
    });
    messenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'getLyrics');
      expect(call.arguments, {'videoId': _track.videoId});
      return {'lyrics': 'First stanza\n\nSecond stanza'};
    });

    Future<TrackLyrics?> load(LyricSource source) =>
        repo.resolve(_track, [source], durationMs: 200000);
    final results = await Future.wait([
      load(LyricSource.lrclib),
      load(LyricSource.lrclib),
      load(LyricSource.youtubeMusic),
    ]);
    expect(requests, 1);
    expect(results[0]?.lines.single.timestampMs, 2000);
    expect(results[0], same(results[1]));
    expect(results[2]?.source, LyricSource.youtubeMusic);
    expect(results[2]?.lines.map((line) => line.text), [
      'First stanza',
      '',
      'Second stanza',
    ]);

    final reopened = repository((_) async => fail('expected cached result'));
    messenger.setMockMethodCallHandler(
      channel,
      (_) async => fail('expected cached result'),
    );
    for (final source in [LyricSource.lrclib, LyricSource.youtubeMusic]) {
      expect(
        (await reopened.resolve(_track, [source], durationMs: 200000))?.source,
        source,
      );
    }
  });

  test(
    'Automatic falls back to YouTube after a transient LRCLIB failure',
    () async {
      final repo = repository((_) async => _json({}, 503));
      messenger.setMockMethodCallHandler(
        channel,
        (_) async => {'lyrics': 'Example line'},
      );
      final loaded = await repo.resolve(_track, [
        LyricSource.lrclib,
        LyricSource.youtubeMusic,
      ], durationMs: 190000);
      expect(loaded?.source, LyricSource.youtubeMusic);
      expect(loaded?.isSynchronized, isFalse);
    },
  );

  test(
    'NetEase skips mismatches and retries a transient lyric failure',
    () async {
      var lyricRequests = 0;
      final repo = repository((request) async {
        expect(request.headers['cookie'], isNull);
        expect(request.url.host, 'music.163.com');
        if (request.url.path == '/api/cloudsearch/pc') {
          return _json({
            'code': 200,
            'result': {
              'songs': [
                {
                  'id': 1,
                  'name': 'Example Song',
                  'ar': [
                    {'name': 'Other Artist'},
                  ],
                  'dt': 190000,
                },
                {
                  'id': 2,
                  'name': 'Example Song',
                  'ar': [
                    {'name': 'Example Artist'},
                  ],
                  'dt': 190000,
                },
              ],
            },
          });
        }
        expect(request.url.queryParameters['id'], '2');
        if (++lyricRequests == 1) return _json({}, 429);
        return _json({
          'code': 200,
          'lrc': {'lyric': '[00:04.00]A NetEase line\n[00:08.00]'},
        });
      });

      Future<TrackLyrics?> load() =>
          repo.resolve(_track, [LyricSource.netease], durationMs: 190000);
      await expectLater(load(), throwsA(anything));
      final match = await load();
      expect(match?.source, LyricSource.netease);
      expect(match?.lines.first.text, 'A NetEase line');
      expect(match?.lines.last.timestampMs, 8000);
    },
  );

  test(
    'QQ Music ranks versions by duration and retries on its alternate hosts',
    () async {
      final repo = repository((request) async {
        if (request.url.host == 'u.y.qq.com') {
          return _json({
            'code': 0,
            'req_1': {'code': 2001},
          });
        }
        if (request.url.host == 'u6.y.qq.com') {
          expect(request.url.path, '/cgi-bin/musicu.fcg');
          expect(request.headers['accept-encoding'], 'identity');
          expect(request.headers['cookie'], isNull);
          final body = jsonDecode(request.url.queryParameters['data']!);
          expect(
            body['req_1']['param']['query'],
            'Example Artist Example Song',
          );
          return _json({
            'code': 0,
            'req_1': {
              'code': 0,
              'data': {
                'body': {
                  'song': {
                    'list': [
                      {
                        'title': 'Example Song',
                        'mid': 'shorter',
                        'interval': 162,
                        'singer': [
                          {'name': 'Example Artist'},
                        ],
                      },
                      {
                        'title': 'Example Song',
                        'mid': 'correct',
                        'interval': 190,
                        'singer': [
                          {'name': 'Example Artist'},
                        ],
                      },
                    ],
                  },
                },
              },
            },
          });
        }
        if (request.url.host == 'c.y.qq.com') return _json({}, 503);
        expect(request.url.host, 'i.y.qq.com');
        expect(request.url.queryParameters['songmid'], 'correct');
        expect(request.url.queryParameters['nobase64'], '1');
        return _json({'code': 0, 'lyric': '[00:03.00]Music &amp; words'});
      });
      final loaded = await repo.resolve(_track, [
        LyricSource.qqMusic,
      ], durationMs: 190000);
      expect(loaded?.source, LyricSource.qqMusic);
      expect(loaded?.lines.single.text, 'Music & words');
      expect(loaded?.lines.single.timestampMs, 3000);
    },
  );

  test(
    'a confirmed LRCLIB miss is cached independently of another provider',
    () async {
      var requests = 0;
      final repo = repository((request) async {
        requests++;
        return request.url.path == '/api/get' ? _json({}, 404) : _json([]);
      });
      for (var i = 0; i < 2; i++) {
        expect(
          await repo.resolve(_track, [LyricSource.lrclib], durationMs: 190000),
          isNull,
        );
      }
      expect(requests, 2);
    },
  );
}
