import 'dart:async';
import 'dart:convert';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:musii/core/database/app_database.dart';
import 'package:musii/core/services/connectivity_service.dart';
import 'package:musii/core/storage/secure_credential_store.dart';
import 'package:musii/features/library/domain/entities/music_entities.dart';
import 'package:musii/features/listenbrainz/data/listenbrainz_api.dart';
import 'package:musii/features/listenbrainz/data/listenbrainz_playback_coordinator.dart';
import 'package:musii/features/listenbrainz/data/listenbrainz_repository.dart';

class _Connectivity extends ConnectivityService {
  bool online = false;
  final changes = StreamController<List<ConnectivityResult>>.broadcast();

  @override
  Future<bool> isOnline() async => online;

  @override
  Stream<List<ConnectivityResult>> get onConnectivityChanged => changes.stream;

  Future<void> dispose() => changes.close();
}

const _track = Track(
  id: 'video',
  sourceId: 'youtube',
  youtubeVideoId: '123',
  title: 'A song',
  normalizedTitle: 'a song',
  artistName: 'An artist',
  albumName: 'A release',
  trackNumber: 4,
  durationMs: 60000,
);

void main() {
  late AppDatabase db;
  late InMemoryCredentialStore credentials;
  late _Connectivity connectivity;
  late List<http.Request> submissions;
  late StreamController<http.Request> submittedRequests;
  late ListenBrainzApi api;
  late ListenBrainzRepository repository;
  late int responseStatus;
  late bool transportOnline;

  ListenBrainzRepository openRepository() {
    final repository = ListenBrainzRepository(
      database: db,
      credentials: credentials,
      connectivity: connectivity,
      api: api,
    );
    addTearDown(repository.dispose);
    return repository;
  }

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    credentials = InMemoryCredentialStore();
    connectivity = _Connectivity();
    submissions = [];
    submittedRequests = StreamController<http.Request>.broadcast();
    responseStatus = 200;
    transportOnline = true;
    addTearDown(connectivity.dispose);
    addTearDown(submittedRequests.close);
    addTearDown(db.close);
    final client = MockClient((request) async {
      expect(request.url.host, 'api.listenbrainz.org');
      expect(request.headers['User-Agent'], contains('Musii'));
      if (request.url.path == '/1/validate-token') {
        expect(request.method, 'GET');
        expect(request.url.query, isEmpty);
        return switch (request.headers['Authorization']) {
          'Token first-token' || 'Token renewed-token' => http.Response(
            '{"valid":true,"user_name":"listener"}',
            200,
          ),
          'Token other-token' => http.Response(
            '{"valid":true,"user_name":"someone-else"}',
            200,
          ),
          _ => http.Response('{"valid":false}', 200),
        };
      }
      expect(request.url.path, '/1/submit-listens');
      expect(request.method, 'POST');
      expect(request.headers['Content-Type'], 'application/json');
      if (!transportOnline) throw http.ClientException('Offline', request.url);
      submissions.add(request);
      submittedRequests.add(request);
      return http.Response('{"status":"ok"}', responseStatus);
    });
    addTearDown(client.close);
    api = ListenBrainzApi(client, requestInterval: Duration.zero);
    repository = openRepository();
  });

  Future<void> enqueueListen() => repository.recordListen(
    trackId: _track.id,
    listenedAt: 1750000000,
    payload: listenBrainzPayload(
      _track,
      durationMs: _track.durationMs,
      listenedAt: 1750000000,
    )!,
  );

  test(
    'validates tokens and restores the account from secure storage',
    () async {
      expect(await repository.connect('invalid'), isFalse);
      expect(await repository.watchAccount().first, isNull);
      expect(await repository.connect(' first-token\n'), isTrue);
      expect(await openRepository().watchAccount().first, (
        username: 'listener',
        needsReconnect: false,
      ));
      await repository.disconnect();
      expect(await openRepository().watchAccount().first, isNull);
    },
  );

  test('sends Now Playing and a single listen after actual playback', () async {
    connectivity.online = true;
    await repository.connect('first-token');
    final startedAt = DateTime.utc(2026, 1, 1);
    var elapsed = Duration.zero;
    final coordinator = ListenBrainzPlaybackCoordinator(
      repository,
      now: () => startedAt,
      elapsed: () => elapsed,
    );
    void update(bool playing) => coordinator.update(
      _track,
      playing: playing,
      duration: const Duration(minutes: 1),
    );

    final nowPlayingSent = submittedRequests.stream.first;
    update(true);
    await nowPlayingSent;
    elapsed = const Duration(seconds: 20);
    update(false);
    elapsed = const Duration(minutes: 5);
    update(false);
    await repository.sync();
    expect(submissions, hasLength(1));
    final nowPlaying = jsonDecode(submissions.first.body);
    expect(nowPlaying['listen_type'], 'playing_now');
    expect(nowPlaying['payload'].single.containsKey('listened_at'), isFalse);

    update(true);
    elapsed += const Duration(seconds: 10);
    update(true);
    elapsed += const Duration(seconds: 20);
    update(true);
    final removed = db
        .select(db.pendingListenBrainzListens)
        .watch()
        .skipWhile((_) => submissions.length < 2)
        .firstWhere((rows) => rows.isEmpty);
    await removed;
    expect(submissions, hasLength(2));
    expect(submissions.last.headers['Authorization'], 'Token first-token');
    final data = jsonDecode(submissions.last.body);
    expect(data['listen_type'], 'single');
    final listen = data['payload'].single;
    expect(listen['listened_at'], startedAt.millisecondsSinceEpoch ~/ 1000);
    expect(listen['track_metadata'], {
      'track_name': 'A song',
      'artist_name': 'An artist',
      'release_name': 'A release',
      'additional_info': {
        'media_player': 'Musii',
        'submission_client': 'Musii',
        'duration_ms': 60000,
        'duration_played_ms': 30000,
        'tracknumber': '4',
        'music_service': 'music.youtube.com',
        'origin_url': 'https://music.youtube.com/watch?v=123',
      },
    });
  });

  for (final playedSeconds in [5, 45]) {
    test(
      'completion checks $playedSeconds seconds of actual playback',
      () async {
        await repository.connect('first-token');
        final track = _track.copyWith(durationMs: 0);
        final startedAt = DateTime.utc(2026, 1, 1);
        var elapsed = Duration.zero;
        final coordinator = ListenBrainzPlaybackCoordinator(
          repository,
          now: () => startedAt,
          elapsed: () => elapsed,
        );
        final nowPlaying = submittedRequests.stream.first;
        coordinator.update(track, playing: true, duration: null);
        await nowPlaying;

        const finalPosition = Duration(seconds: 45);
        elapsed = Duration(seconds: playedSeconds);
        coordinator.update(track, playing: false, duration: null);
        final single = playedSeconds == 45
            ? submittedRequests.stream.first
            : null;
        coordinator.complete(track, duration: null, position: finalPosition);
        coordinator.complete(track, duration: null, position: finalPosition);
        if (single == null) {
          await repository.sync();
          expect(submissions, hasLength(1));
        } else {
          final data = jsonDecode((await single).body);
          expect(data['listen_type'], 'single');
          final listen = data['payload'].single;
          expect(
            listen['listened_at'],
            startedAt.millisecondsSinceEpoch ~/ 1000,
          );
          final info = listen['track_metadata']['additional_info'];
          expect(info['duration_ms'], 45000);
          expect(info['duration_played_ms'], 45000);
          await repository.sync();
          expect(submissions, hasLength(2));
        }
      },
    );
  }

  test(
    'submits history when the request works despite an offline signal',
    () async {
      expect(await connectivity.isOnline(), isFalse);
      await repository.connect('first-token');
      await enqueueListen();
      await repository.sync();
      expect(submissions, hasLength(1));
      expect(await db.select(db.pendingListenBrainzListens).get(), isEmpty);
    },
  );

  test(
    'persists offline listens and uploads them after reconnecting',
    () async {
      transportOnline = false;
      await repository.connect('first-token');
      await enqueueListen();
      await enqueueListen();
      expect(
        await db.select(db.pendingListenBrainzListens).get(),
        hasLength(1),
      );
      expect(submissions, isEmpty);

      repository.dispose();
      repository = openRepository()..start();
      await repository.sync();
      transportOnline = true;
      connectivity.changes.add([ConnectivityResult.wifi]);
      await db
          .select(db.pendingListenBrainzListens)
          .watch()
          .firstWhere((rows) => rows.isEmpty);
      expect(submissions, hasLength(1));
    },
  );

  test(
    'retains listens after revocation and scopes the queue to its user',
    () async {
      connectivity.online = true;
      responseStatus = 401;
      await repository.connect('first-token');
      await enqueueListen();
      await repository.sync();
      expect(await repository.watchAccount().first, (
        username: 'listener',
        needsReconnect: true,
      ));
      expect(
        await db.select(db.pendingListenBrainzListens).get(),
        hasLength(1),
      );

      responseStatus = 200;
      await repository.connect('other-token');
      await repository.sync();
      expect(submissions, hasLength(1));
      await repository.connect('renewed-token');
      await repository.sync();
      expect(submissions, hasLength(2));
      expect(submissions.last.headers['Authorization'], 'Token renewed-token');
      expect(await db.select(db.pendingListenBrainzListens).get(), isEmpty);
    },
  );

  test('a private Drive listen omits its file path and requires an artist', () {
    const track = Track(
      id: 'private',
      sourceId: 'drive',
      driveFileId: 'private-file-id',
      localPath: '/private/song.mp3',
      title: 'Private song',
      normalizedTitle: 'private song',
      artistName: 'An artist',
    );
    final payload = listenBrainzPayload(track, durationMs: 0);
    expect((payload!['track_metadata'] as Map)['additional_info'], {
      'media_player': 'Musii',
      'submission_client': 'Musii',
    });
    expect(
      listenBrainzPayload(track.copyWith(artistName: '  '), durationMs: 0),
      isNull,
    );
  });

  for (final ambiguous in [false, true]) {
    test(
      'artist stats ${ambiguous ? 'skip ambiguous artists' : 'use ListenBrainz popularity'}',
      () async {
        const artistId = 'e30fdc9e-9918-46e5-95da-1f421cd16a12';
        const otherId = 'd00a2c9f-3d26-41b0-8a2a-d48f29736d2b';
        var popularityCalls = 0;
        final client = MockClient((request) async {
          if (request.url.host == 'musicbrainz.org') {
            expect(request.url.path, '/ws/2/artist');
            expect(
              request.url.queryParameters['query'],
              'artist:"Blue Harbor"',
            );
            return http.Response(
              jsonEncode({
                'artists': [
                  {'id': artistId, 'name': 'Blue Harbor'},
                  {
                    'id': otherId,
                    'name': ambiguous ? 'Blue Harbor' : 'New Harbor',
                  },
                ],
              }),
              200,
            );
          }
          popularityCalls++;
          expect(request.url.path, '/1/popularity/artist');
          expect(jsonDecode(request.body), {
            'artist_mbids': [artistId],
          });
          return http.Response(
            jsonEncode([
              {
                'artist_mbid': artistId,
                'total_listen_count': 86,
                'total_user_count': 24,
              },
            ]),
            200,
          );
        });
        addTearDown(client.close);
        final result = await ListenBrainzApi(client)
            .getStats(listenBrainzArtistQuery('Blue Harbor'));
        expect(
          result,
          ambiguous ? null : (mbid: artistId, listens: 86, listeners: 24),
        );
        expect(popularityCalls, ambiguous ? 0 : 1);
      },
    );
  }

  test(
    'track stats prefer a matching release and use its ListenBrainz counts',
    () async {
      const live = 'e30fdc9e-9918-46e5-95da-1f421cd16a12';
      const studio = 'd00a2c9f-3d26-41b0-8a2a-d48f29736d2b';
      final client = MockClient((request) async {
        expect(request.headers['Authorization'], isNull);
        if (request.url.host == 'musicbrainz.org') {
          expect(request.url.path, '/ws/2/recording');
          return http.Response(
            jsonEncode({
              'recordings': [
                {
                  'id': live,
                  'title': 'A song',
                  'artist-credit': [
                    {'name': 'An artist'},
                  ],
                  'releases': [
                    {'title': 'Live'},
                  ],
                },
                {
                  'id': studio,
                  'title': 'A song',
                  'artist-credit': [
                    {'name': 'An artist'},
                  ],
                  'releases': [
                    {'title': 'A release'},
                  ],
                },
              ],
            }),
            200,
          );
        }

        expect(request.url.path, '/1/popularity/recording');
        expect(jsonDecode(request.body), {
          'recording_mbids': [studio],
        });
        return http.Response(
          jsonEncode([
            {
              'recording_mbid': studio,
              'total_listen_count': 42,
              'total_user_count': 7,
            },
          ]),
          200,
        );
      });
      addTearDown(client.close);

      final result = await ListenBrainzApi(client).getStats((
        type: ListenBrainzItemType.track,
        title: _track.title,
        artist: _track.artistName,
        release: _track.albumName,
      ));
      expect(result, (mbid: studio, listens: 42, listeners: 7));
    },
  );
}
