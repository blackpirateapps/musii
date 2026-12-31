import 'dart:async';
import 'dart:io';

import 'package:audio_service/audio_service.dart' show AudioServiceShuffleMode;
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';
import 'package:mocktail/mocktail.dart';
import 'package:musii/core/database/app_database.dart';
import 'package:musii/core/result/result.dart';
import 'package:musii/core/services/connectivity_service.dart';
import 'package:musii/core/storage/secure_credential_store.dart';
import 'package:musii/features/cache/domain/entities/cache_entry.dart';
import 'package:musii/features/jam/domain/jam_protocol.dart';
import 'package:musii/features/library/domain/entities/music_entities.dart';
import 'package:musii/features/listenbrainz/data/listenbrainz_playback_coordinator.dart';
import 'package:musii/features/playback/data/repositories/playback_repository_impl.dart';
import 'package:musii/features/playback/domain/entities/playback_state.dart';
import 'package:musii/features/playback/domain/entities/sleep_timer.dart';
import 'package:musii/features/recently_played/data/repositories/recently_played_repository_impl.dart';
import 'package:musii/features/youtube_music/data/youtube_music_account_repository.dart';
import 'package:musii/features/youtube_music/data/youtube_music_client.dart';
import 'package:musii/features/youtube_music/data/youtube_music_playback_history.dart';
import 'package:musii/features/youtube_music/data/youtube_music_repository.dart';
import 'package:musii/features/youtube_music/domain/youtube_music_account.dart';
import 'package:musii/features/youtube_music/domain/youtube_music_collection.dart';
import 'package:musii/features/youtube_music/domain/youtube_music_link.dart';

class _Player extends Mock implements AudioPlayer {}

class _ManualSleepTimer extends SoloSleepTimerController {
  late void Function() expire;

  @override
  void start(SoloSleepTimer timer, void Function() expire) {
    this.expire = expire;
    value = timer;
  }
}

class _DriveCache extends Mock implements CacheRepository {
  _DriveCache() {
    when(() => getCachedAudioFile(any())).thenAnswer((_) async => null);
    when(() => cacheYouTubeStream(any(), any())).thenAnswer((_) async {});
  }
}

class _Recents extends Mock implements RecentlyPlayedRepository {}

class _Connectivity extends Mock implements ConnectivityService {}

class _ListenBrainz extends Mock implements ListenBrainzPlaybackCoordinator {}

class _JamDelegate implements JamPlaybackDelegate {
  final actions = <JamAction>[];
  List<Track>? collection;

  @override
  bool shuffleMode = false;

  @override
  AudioRepeatMode repeatMode = AudioRepeatMode.off;

  @override
  bool get supportsPlaybackModes => true;

  @override
  void setPlaybackMode({bool? shuffle, AudioRepeatMode? repeat}) {
    shuffleMode = shuffle ?? shuffleMode;
    repeatMode = repeat ?? repeatMode;
  }

  @override
  bool controlsPlayback = false;

  @override
  bool locallySuspended = false;

  @override
  bool get canRetryLocalPlayback => false;

  @override
  void intent(JamAction action, {Duration? position, Track? track}) {
    actions.add(action);
  }

  @override
  Future<void> playCollection(List<Track> tracks) async {
    collection = tracks;
  }

  @override
  Future<void> enqueueCollection(
    List<Track> tracks, {
    bool next = false,
  }) async {
    actions.add(next ? JamAction.enqueueNext : JamAction.enqueueCollection);
    collection = tracks;
  }

  @override
  void playbackReady({bool reloaded = false}) {}

  @override
  void playbackBuffering() {}

  @override
  void playbackFailed() {}

  @override
  void suspendLocally() => locallySuspended = true;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const videoId = 'dQw4w9WgXcQ';
  const link = 'https://music.youtube.com/watch?v=$videoId';
  const channel = MethodChannel('musii/youtube_music_test');

  setUpAll(() {
    final YouTubeAudioStream stream = (
      uri: Uri.https('example.com', '/audio'),
      format: null,
      bitrate: null,
      sampleRate: null,
      channels: null,
      fileSize: null,
    );
    registerFallbackValue(stream);
  });

  test('song links must use an allowed host and a valid video ID', () {
    expect(youtubeVideoIdFromLink('$link&list=playlist'), videoId);
    expect(youtubeVideoIdFromLink('https://youtu.be/$videoId'), videoId);
    expect(
      youtubeVideoIdFromLink('https://www.youtube.com/watch?v=$videoId'),
      videoId,
    );
    expect(
      youtubeVideoIdFromLink('https://music.youtube.com/playlist?list=abc'),
      isNull,
    );
    expect(
      youtubeVideoIdFromLink(
        'https://music.youtube.com.example/watch?v=$videoId',
      ),
      isNull,
    );
    expect(youtubeVideoIdFromLink('https://youtu.be/invalid'), isNull);
  });

  test('Musii song links keep the Worker host and validate the video ID', () {
    const videoId = 'dQw4w9WgXcQ';
    const worker = 'https://jam.blackpiratex.com';
    final link = musiiSongLink(videoId).toString();
    expect(link, '$worker/song/$videoId');
    expect(musiiSongVideoId(link), videoId);
    expect(youtubeVideoIdFromLink(link), videoId);
    expect(musiiSongVideoId('musii://song/$videoId'), videoId);
    expect(musiiSongLink('invalid'), isNull);
    for (final invalid in [
      'https://music.youtube.com/watch?v=$videoId',
      'https://jam.blackpiratex.com.example/song/$videoId',
      'https://example@jam.blackpiratex.com/song/$videoId',
      'https://jam.blackpiratex.com:444/song/$videoId',
      '$worker/song/$videoId/extra',
      '$worker/join/$videoId',
      '$worker/song/invalid',
      'musii://join/$videoId',
    ]) {
      expect(musiiSongVideoId(invalid), isNull, reason: invalid);
    }
  });

  test(
    'catalog fills missing albums by video ID and reuses saved names',
    () async {
      final database = AppDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      const client = YouTubeMusicClient(channel);
      final repository = YouTubeMusicRepository(
        database,
        client,
        YouTubeMusicAccountRepository(InMemoryCredentialStore(), client),
      );
      const unknownId = '5NV6Rdv1a3I';
      const tracks = [
        {'videoId': videoId, 'title': 'Song'},
        {'videoId': unknownId, 'title': 'Video'},
      ];
      final page = {
        'sections': [
          {'title': 'Songs', 'tracks': tracks},
        ],
      };
      final albumRequests = <List<Object?>>[];
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(channel, (call) async {
        switch (call.method) {
          case 'getHome':
            final arguments = call.arguments as Map;
            expect(arguments['region'], 'IN');
            expect(arguments.containsKey('cookie'), isFalse);
            return {
              'sections': [
                {
                  'title': 'Songs',
                  'tracks': [
                    {...tracks.first, 'rank': 7},
                    ...tracks.skip(1),
                  ],
                  'nextPage': 'songs-next',
                },
              ],
              'nextPage': 'feed-next',
            };
          case 'getCollection':
            return {
              ...page,
              'albumHeader': {
                'title': 'Collection Title',
                'artist': 'Album Artist',
                'artistId': 'UCartist',
                'year': 2007,
                'canonicalUrl': 'https://music.youtube.com/browse/MPRE_album',
                'playlistId': 'OLAK5uy_album',
                'artworkUrl': 'https://lh3.googleusercontent.com/cover',
              },
            };
          case 'searchSongs':
            return {'tracks': tracks};
          case 'getAlbumNames':
            albumRequests.add((call.arguments as Map)['videoIds'] as List);
            if (albumRequests.length > 1) {
              throw PlatformException(code: 'network');
            }
            return {videoId: 'Resolved Album', 'unrequested': 'Other Album'};
          default:
            fail('Unexpected YouTube Music method: ${call.method}');
        }
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

      final home = await repository.browseHome(
        YouTubeDiscoveryFeed.explore,
        'IN',
      );
      expect(home.shelves.single.ranks, isEmpty);
      expect(home.shelves.single.nextPage, 'songs-next');
      expect(home.nextPage, 'feed-next');
      final charts = await repository.browseHome(
        YouTubeDiscoveryFeed.charts,
        'IN',
      );
      expect(charts.shelves.single.ranks, {videoId: 7});
      final homeTracks = home.shelves.single.section.tracks;
      expect(homeTracks.map((track) => track.albumName), [null, null]);
      expect(albumRequests, isEmpty);
      await repository.saveTracks(homeTracks);

      final search = await repository.searchSongs('Song');
      expect(search.tracks.map((track) => track.albumName), [
        'Resolved Album',
        null,
      ]);
      expect(albumRequests, [
        [videoId, unknownId],
      ]);

      final album = await repository.browseAlbum((
        browseId: 'VLOLAK5uy_album',
        category: YouTubeMusicCategory.albums,
        title: 'Search result',
        subtitle: null,
        artworkUrl: null,
      ));
      expect(album.header?.artistId, 'UCartist');
      expect(album.header?.year, 2007);
      expect(album.header?.canonicalBrowseId, 'MPRE_album');
      expect(album.header?.playlistId, 'OLAK5uy_album');
      expect(
        album.header?.artworkUrl,
        'https://lh3.googleusercontent.com/cover',
      );
      expect(album.tracks.map((track) => track.albumName), [
        'Collection Title',
        'Collection Title',
      ]);
      expect(
        album.tracks.first.artworkUrl,
        'https://lh3.googleusercontent.com/cover',
      );
      final refreshedSearch = await repository.searchSongs('Song');
      expect(refreshedSearch.tracks.map((track) => track.albumName), [
        'Resolved Album',
        'Collection Title',
      ]);
      expect(albumRequests, hasLength(1));
    },
  );

  test(
    'mixed queue restores and ignores a stream resolved after skipping',
    () async {
      final database = AppDatabase(NativeDatabase.memory());
      addTearDown(database.close);

      const client = YouTubeMusicClient(channel);
      final repository = YouTubeMusicRepository(
        database,
        client,
        YouTubeMusicAccountRepository(InMemoryCredentialStore(), client),
      );
      final lateStream = Completer<Map<String, String>>();
      final albumLookup = Completer<Map<String, String>>();
      final resolving = Completer<void>();
      final watchtime = Completer<Map<Object?, Object?>>();
      var resolves = 0;
      const freshUrl = 'https://example.com/fresh';
      const retryUrl = 'https://example.com/refreshed';
      const lateUrl = 'https://example.com/stale';
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'getPlaybackTracking') {
          expect((call.arguments as Map)['videoId'], videoId);
          return {
            'playback': 'https://s.youtube.com/api/stats/playback',
            'watchtime': 'https://s.youtube.com/api/stats/watchtime',
          };
        }
        if (call.method == 'reportPlayback') {
          final arguments = call.arguments as Map<Object?, Object?>;
          if (arguments['kind'] == 'watchtime' && !watchtime.isCompleted) {
            watchtime.complete(arguments);
          }
          return <String, Object?>{};
        }
        if (call.method == 'getAlbumNames') {
          expect(call.arguments, {
            'videoIds': [videoId],
          });
          return albumLookup.future;
        }
        expect(call.arguments, {'videoId': videoId});
        if (call.method == 'getTrack') {
          return {
            'title': 'YouTube Song',
            'artist': 'Artist',
            'albumName': 'YouTube Album',
            'durationMs': 23000,
          };
        }
        expect(call.method, 'resolveAudio');
        resolves++;
        if (resolves == 1) {
          resolving.complete();
          return lateStream.future;
        }
        return {
          'url': resolves == 2 ? freshUrl : retryUrl,
          'format': 'm4a',
          'bitrate': 137064,
          'sampleRate': 44100,
          'channels': 2,
          'fileSize': 5983881,
        };
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

      final imported = (await repository.importLink(link)).dataOrNull!;
      final again = (await repository.importLink('https://youtu.be/$videoId'))
          .dataOrNull!;
      expect(again.id, imported.id);
      expect(imported.albumName, 'YouTube Album');
      const withoutAlbum = Track(
        id: 'youtube_$videoId',
        sourceId: 'source_youtube_music',
        youtubeVideoId: videoId,
        title: 'YouTube Song',
        normalizedTitle: 'youtube song',
      );
      await repository.saveTracks([withoutAlbum]);
      expect(
        (await database.select(database.tracks).getSingle()).albumName,
        'YouTube Album',
      );
      for (final id in ['a', 'b']) {
        await database.customStatement(
          '''
        INSERT INTO tracks
          (id, drive_file_id, source_id, title, normalized_title, created_at, updated_at)
        VALUES (?, ?, 'source_gdrive', ?, ?, 1, 1)
      ''',
          [id, id, id, id],
        );
      }
      const first = Track(
        id: 'a',
        driveFileId: 'a',
        sourceId: 'source_gdrive',
        title: 'a',
        normalizedTitle: 'a',
      );
      const last = Track(
        id: 'b',
        driveFileId: 'b',
        sourceId: 'source_gdrive',
        title: 'b',
        normalizedTitle: 'b',
      );

      final player = _Player();
      final errors = StreamController<PlayerException>.broadcast(sync: true);
      final positions = StreamController<Duration>.broadcast(sync: true);
      addTearDown(errors.close);
      addTearDown(positions.close);
      when(() => player.errorStream).thenAnswer((_) => errors.stream);
      when(() => player.playbackEventStream)
          .thenAnswer((_) => const Stream.empty());
      when(() => player.playerStateStream)
          .thenAnswer((_) => const Stream.empty());
      when(() => player.positionStream).thenAnswer((_) => positions.stream);
      when(() => player.durationStream).thenAnswer((_) => const Stream.empty());
      when(() => player.pause()).thenAnswer((_) async {});
      when(() => player.play()).thenAnswer((_) async {});
      when(() => player.position).thenReturn(Duration.zero);
      when(() => player.duration).thenReturn(const Duration(seconds: 23));
      when(() => player.playing).thenReturn(true);
      when(() => player.speed).thenReturn(1);
      when(() => player.bufferedPosition).thenReturn(Duration.zero);
      when(() => player.processingState).thenReturn(ProcessingState.ready);
      when(
        () => player.setFilePath(
          any(),
          initialPosition: any(named: 'initialPosition'),
        ),
      ).thenAnswer((_) async => const Duration(seconds: 23));
      when(
        () => player.setUrl(
          any(),
          initialPosition: any(named: 'initialPosition'),
        ),
      ).thenAnswer((_) async => const Duration(seconds: 23));

      registerFallbackValue(first);
      final cache = _DriveCache();
      final connectivity = _Connectivity();
      when(() => cache.getOrDownloadTrack(any())).thenAnswer((call) async {
        final track = call.positionalArguments.single as Track;
        expect(track.driveFileId, isNotNull);
        return Result.success(File('/${track.id}.mp3'));
      });
      when(() => connectivity.isWifiConnected()).thenAnswer((_) async => false);
      MusiiAudioHandler handler() => MusiiAudioHandler(
        cacheRepository: cache,
        recentlyPlayedRepository: _Recents(),
        database: database,
        connectivityService: connectivity,
        youtubeMusic: client,
        player: player,
      );
      var elapsed = Duration.zero;
      final playback = handler()
        ..youtubeMusicHistory = (YouTubeMusicPlaybackHistory(
          client,
          cookieFor: (_) => 'SAPISID=test',
          onAuthenticationFailure: (_) =>
              fail('Unexpected authentication failure'),
          elapsed: () => elapsed,
        )..configure(const YouTubeMusicAccount('YouTube account')));
      const savedDrivePosition = Duration(seconds: 5);
      await PlaybackRepositoryImpl(audioHandler: playback).playTrack(
        first,
        queue: [first, imported, last, withoutAlbum],
        initialPosition: savedDrivePosition,
      );
      verify(
        () => player.setFilePath('/a.mp3', initialPosition: savedDrivePosition),
      ).called(1);
      expect(playback.currentSnapshot.canSeek, isTrue);
      final skippedLoad = playback.skipToNext();
      await resolving.future;
      await playback.skipToNext();
      lateStream.complete({'url': lateUrl});
      await skippedLoad;
      verifyNever(
        () => player.setUrl(
          lateUrl,
          initialPosition: any(named: 'initialPosition'),
        ),
      );
      expect(playback.currentSnapshot.currentTrack?.id, last.id);

      await (database.update(database.tracks)
            ..where((row) => row.youtubeVideoId.equals(videoId)))
          .write(const TracksCompanion(albumName: Value(null)));
      final albumUpdated = playback.snapshotStream.firstWhere(
        (state) =>
            state.currentTrack?.youtubeVideoId == videoId &&
            state.currentTrack?.albumName == 'YouTube Album',
      );
      await playback.skipToNext();
      expect(playback.currentSnapshot.queueIndex, 3);
      expect(playback.currentSnapshot.currentTrack?.albumName, isNull);
      albumLookup.complete({videoId: 'YouTube Album'});
      final playingTrack = (await albumUpdated).currentTrack!;
      expect(playingTrack.youtubeVideoId, videoId);
      expect(playingTrack.albumName, 'YouTube Album');
      expect(playingTrack.format, 'm4a');
      expect(playingTrack.bitrate, 137064);
      expect(playingTrack.sampleRate, 44100);
      expect(playingTrack.channels, 2);
      expect(playingTrack.fileSize, 5983881);
      expect(playback.mediaItem.value?.album, 'YouTube Album');
      verify(() => player.setUrl(freshUrl, initialPosition: Duration.zero))
          .called(1);

      const resumePosition = Duration(seconds: 9);
      positions.add(Duration.zero);
      elapsed = resumePosition;
      when(() => player.position).thenReturn(resumePosition);
      positions.add(resumePosition);
      final reported = await watchtime.future;
      expect(reported['start'], '0.000');
      expect(reported['end'], '9.000');
      final recovered = playback.snapshotStream.firstWhere(
        (snapshot) =>
            !snapshot.isLoadingTrack && snapshot.position == resumePosition,
      );
      errors.add(PlayerException(0, 'Source error', 0));
      await recovered;
      verify(() => player.setUrl(retryUrl, initialPosition: resumePosition))
          .called(1);

      final restored = handler();
      await restored.restoreSavedState();
      expect(restored.currentSnapshot.queue.map((track) => track.id), [
        first.id,
        imported.id,
        last.id,
        imported.id,
      ]);
      expect(restored.currentSnapshot.queueIndex, 3);
      expect(restored.currentSnapshot.currentTrack?.youtubeVideoId, videoId);
      expect(restored.currentSnapshot.currentTrack?.albumName, 'YouTube Album');
      expect(restored.currentSnapshot.isPlaying, isFalse);
      expect(restored.currentSnapshot.canSeek, isFalse);

      when(() => cache.getCachedAudioFile(imported.id))
          .thenAnswer((_) async => File('/downloaded-song.webm'));
      clearInteractions(player);
      await restored.play();
      verify(
        () => player.setFilePath(
          '/downloaded-song.webm',
          initialPosition: resumePosition,
        ),
      ).called(1);
      verifyNever(
        () => player.setUrl(
          any(),
          initialPosition: any(named: 'initialPosition'),
        ),
      );
      when(() => cache.getCachedAudioFile(imported.id))
          .thenAnswer((_) async => null);

      final transport = PlaybackRepositoryImpl(audioHandler: playback);
      final collection = [first, imported, last];
      await transport.playCollection(collection, startIndex: 0, shuffle: true);
      expect(playback.currentSnapshot.shuffleMode, isTrue);
      expect(
        playback.currentSnapshot.queue.map((track) => track.id),
        unorderedEquals(collection.map((track) => track.id)),
      );
      expect(
        playback.currentSnapshot.currentTrack?.id,
        playback.currentSnapshot.queue.first.id,
      );
      expect(
        playback.playbackState.value.shuffleMode,
        AudioServiceShuffleMode.all,
      );

      await transport.toggleShuffle();
      expect(
        playback.playbackState.value.shuffleMode,
        AudioServiceShuffleMode.none,
      );

      expect(
        playback.currentSnapshot.queue.map((track) => track.id),
        collection.map((track) => track.id),
      );
      final selected = playback.currentSnapshot.currentTrack?.id;
      expect(collection[playback.currentSnapshot.queueIndex].id, selected);

      await transport.playCollection(collection, startIndex: 0, shuffle: true);
      await transport.playCollection(collection, startIndex: 1, shuffle: false);
      expect(
        playback.currentSnapshot.queue.map((track) => track.id),
        collection.map((track) => track.id),
      );
      expect(playback.currentSnapshot.currentTrack?.id, imported.id);
      expect(playback.currentSnapshot.queueIndex, 1);
      expect(playback.currentSnapshot.shuffleMode, isFalse);
      expect(
        playback.playbackState.value.shuffleMode,
        AudioServiceShuffleMode.none,
      );
    },
  );

  Future<void> checkSoloSleepTimer({required bool finishCurrentSong}) async {
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    const client = YouTubeMusicClient(channel);
    const current = Track(
      id: 'youtube_dQw4w9WgXcQ',
      sourceId: 'source_youtube_music',
      youtubeVideoId: videoId,
      title: 'Current song',
      normalizedTitle: 'current song',
      albumName: 'Album',
      durationMs: 23_000,
    );
    registerFallbackValue(current);
    final catalog = YouTubeMusicRepository(
      database,
      client,
      YouTubeMusicAccountRepository(InMemoryCredentialStore(), client),
    );
    await catalog.saveTracks([current]);

    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
      channel,
      (_) async => {'url': 'https://example.com/audio'},
    );
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

    final player = _Player();
    final states = StreamController<PlayerState>.broadcast(sync: true);
    addTearDown(states.close);
    final completed = Completer<void>();
    final recents = _Recents();
    when(() => recents.recordPlayback(current.id, 23_000, true))
        .thenAnswer((_) async {
          completed.complete();
        });
    when(() => player.errorStream).thenAnswer((_) => const Stream.empty());
    when(() => player.playbackEventStream)
        .thenAnswer((_) => const Stream.empty());
    when(() => player.playerStateStream).thenAnswer((_) => states.stream);
    when(() => player.positionStream).thenAnswer((_) => const Stream.empty());
    when(() => player.durationStream).thenAnswer((_) => const Stream.empty());
    when(() => player.play()).thenAnswer((_) async {});
    when(() => player.pause()).thenAnswer((_) async {});
    when(() => player.position).thenReturn(Duration.zero);
    when(() => player.duration).thenReturn(const Duration(seconds: 23));
    when(() => player.playing).thenReturn(false);
    when(() => player.speed).thenReturn(1);
    when(() => player.bufferedPosition).thenReturn(Duration.zero);
    when(() => player.processingState).thenReturn(ProcessingState.ready);
    when(
      () =>
          player.setUrl(any(), initialPosition: any(named: 'initialPosition')),
    ).thenAnswer((_) async => const Duration(seconds: 23));
    final connectivity = _Connectivity();
    when(() => connectivity.isWifiConnected()).thenAnswer((_) async => false);
    final sleepTimer = _ManualSleepTimer();
    addTearDown(sleepTimer.dispose);
    final handler = MusiiAudioHandler(
      cacheRepository: _DriveCache(),
      recentlyPlayedRepository: recents,
      database: database,
      connectivityService: connectivity,
      youtubeMusic: client,
      player: player,
      sleepTimer: sleepTimer,
    );
    await handler.loadAndPlayTrack(current, queue: [current, current]);
    expect(
      handler.setSleepTimer(minutes: 5, finishCurrentSong: finishCurrentSong),
      isTrue,
    );
    clearInteractions(player);
    when(() => player.playing).thenReturn(true);
    if (!finishCurrentSong) {
      when(() => player.pause()).thenAnswer((_) async {
        when(() => player.playing).thenReturn(false);
      });
      when(() => recents.recordPlayback(current.id, 0, false))
          .thenAnswer((_) async => completed.complete());
      sleepTimer.expire();
      await completed.future.timeout(const Duration(seconds: 2));
      expect(sleepTimer.value, isNull);
      expect(handler.currentSnapshot.isPlaying, isFalse);
      expect(handler.currentSnapshot.queueIndex, 0);
      verify(() => player.pause()).called(1);
      verifyNever(() => player.play());
      return;
    }
    sleepTimer.expire();
    expect(sleepTimer.value?.isFinishingSong, isTrue);
    verifyNever(() => player.pause());
    when(() => player.pause()).thenAnswer((_) async {
      await Future<void>.value();
      states.add(PlayerState(false, ProcessingState.completed));
    });
    when(() => player.position).thenReturn(const Duration(seconds: 23));
    when(() => player.processingState).thenReturn(ProcessingState.completed);
    states.add(PlayerState(true, ProcessingState.completed));
    await completed.future.timeout(const Duration(seconds: 2));
    await Future<void>.delayed(Duration.zero);
    expect(sleepTimer.value, isNull);
    expect(handler.currentSnapshot.isPlaying, isFalse);
    expect(handler.currentSnapshot.queueIndex, 0);
    verify(() => player.pause()).called(1);
    verifyNever(() => player.play());
  }

  test(
    'a timed solo sleep timer pauses after the current song by default',
    () => checkSoloSleepTimer(finishCurrentSong: true),
  );

  test(
    'a timed solo sleep timer can pause during the current song',
    () => checkSoloSleepTimer(finishCurrentSong: false),
  );

  test('Jam fences stale resolves, uses direct player actions, and restores the solo queue paused', () async {
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    const client = YouTubeMusicClient(channel);
    final catalog = YouTubeMusicRepository(
      database,
      client,
      YouTubeMusicAccountRepository(InMemoryCredentialStore(), client),
    );
    const solo = Track(
      id: 'youtube_dQw4w9WgXcQ',
      sourceId: 'source_youtube_music',
      youtubeVideoId: videoId,
      title: 'Solo track',
      albumName: 'Solo album',
      normalizedTitle: 'solo track',
      durationMs: 23000,
    );
    const jamTrack = Track(
      id: 'youtube_djV11Xbc914',
      sourceId: 'source_youtube_music',
      youtubeVideoId: 'djV11Xbc914',
      title: 'Room track',
      albumName: 'Room album',
      normalizedTitle: 'room track',
      durationMs: 23000,
    );
    await catalog.saveTracks([solo, jamTrack]);
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final stale = Completer<Map<String, String>>();
    final resolverCalled = Completer<void>();
    var resolves = 0;
    const soloUrl = 'https://example.com/solo';
    const freshUrl = 'https://example.com/room';
    const staleUrl = 'https://example.com/stale';
    messenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'resolveAudio');
      if (call.arguments['videoId'] == videoId) return {'url': soloUrl};
      if (++resolves == 1) {
        resolverCalled.complete();
        return stale.future;
      }
      return {'url': freshUrl};
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    final player = _Player();
    final playerStates = StreamController<PlayerState>.broadcast(sync: true);
    addTearDown(playerStates.close);
    when(() => player.errorStream).thenAnswer((_) => const Stream.empty());
    when(() => player.playbackEventStream)
        .thenAnswer((_) => const Stream.empty());
    when(() => player.playerStateStream).thenAnswer((_) => playerStates.stream);
    when(() => player.positionStream).thenAnswer((_) => const Stream.empty());
    when(() => player.durationStream).thenAnswer((_) => const Stream.empty());
    when(() => player.pause()).thenAnswer((_) async {});
    when(() => player.stop()).thenAnswer((_) async {});
    when(() => player.play()).thenAnswer((_) async {});
    when(() => player.setSpeed(1)).thenAnswer((_) async {});
    const roomPosition = Duration(seconds: 2);
    when(() => player.seek(roomPosition)).thenAnswer((_) async {});
    const soloPosition = Duration(seconds: 6);
    when(() => player.position).thenReturn(soloPosition);
    when(() => player.duration).thenReturn(const Duration(seconds: 23));
    when(() => player.playing).thenReturn(false);
    when(() => player.speed).thenReturn(1);
    when(() => player.bufferedPosition).thenReturn(Duration.zero);
    when(() => player.processingState).thenReturn(ProcessingState.ready);
    when(
      () =>
          player.setUrl(any(), initialPosition: any(named: 'initialPosition')),
    ).thenAnswer((_) async => const Duration(seconds: 23));
    final connectivity = _Connectivity();
    when(() => connectivity.isWifiConnected()).thenAnswer((_) async => false);
    final recents = _Recents();
    when(
      () => recents.recordPlayback(
        jamTrack.id,
        soloPosition.inMilliseconds,
        true,
      ),
    ).thenAnswer((_) async {});
    final listenBrainz = _ListenBrainz();
    registerFallbackValue(jamTrack);
    final cache = _DriveCache();
    final handler = MusiiAudioHandler(
      cacheRepository: cache,
      recentlyPlayedRepository: recents,
      listenBrainzCoordinator: listenBrainz,
      database: database,
      connectivityService: connectivity,
      youtubeMusic: client,
      player: player,
    );
    await handler.loadAndPlayTrack(solo, queue: [solo, jamTrack]);
    verify(() => player.play()).called(1);
    final delegate = _JamDelegate();
    await handler.beginJam(delegate);
    expect(handler.currentSnapshot.currentTrack, isNull);
    await handler.loadAndPlayTrack(jamTrack);
    delegate.controlsPlayback = true;
    handler.toggleShuffle();
    handler.cycleRepeatMode();
    handler.updateJamControls();
    expect(handler.currentSnapshot.shuffleMode, isTrue);
    expect(handler.currentSnapshot.repeatMode, AudioRepeatMode.all);
    handler.playLast(jamTrack);
    await handler.loadAndPlayTrack(jamTrack);
    expect(delegate.actions, [
      JamAction.enqueue,
      JamAction.enqueue,
      JamAction.playTrack,
    ]);
    final repository = PlaybackRepositoryImpl(audioHandler: handler);
    final collection = [
      jamTrack,
      solo,
      jamTrack.copyWith(title: 'Another occurrence'),
    ];
    await repository.playCollection(collection, startIndex: 0, shuffle: false);
    expect(delegate.collection, collection);
    await repository.playCollection(collection, startIndex: 1, shuffle: false);
    expect(delegate.collection, collection.skip(1));
    await repository.playCollection(collection, startIndex: 0, shuffle: true);
    expect(delegate.collection, unorderedEquals(collection));
    delegate.actions.clear();
    await repository.clearUpNext();
    await repository.clearQueue();
    expect(delegate.actions, [JamAction.clearUpNext, JamAction.clearUpNext]);
    delegate.actions.clear();
    delegate.controlsPlayback = false;
    var firstCurrent = true;
    final old = handler.prepareJamTrack(
      delegate,
      'old',
      jamTrack,
      position: Duration.zero,
      stillCurrent: () => firstCurrent,
    );
    await resolverCalled.future;
    firstCurrent = false;
    await handler.prepareJamTrack(
      delegate,
      'new',
      jamTrack,
      position: roomPosition,
      stillCurrent: () => true,
    );
    stale.complete({'url': staleUrl});
    await old;
    verifyNever(() => player.setUrl(staleUrl, initialPosition: Duration.zero));
    verify(() => player.setUrl(freshUrl, initialPosition: roomPosition))
        .called(1);
    verifyNever(() => player.play());
    expect(handler.currentSnapshot.canSeek, isFalse);
    await handler.seek(roomPosition);
    expect(delegate.actions, [JamAction.seek]);
    await handler.followJam(
      delegate,
      'new',
      position: roomPosition,
      seek: false,
      playing: false,
      stillCurrent: () => true,
    );
    verifyNever(() => player.seek(roomPosition));
    await handler.followJam(
      delegate,
      'new',
      position: roomPosition,
      playing: true,
      stillCurrent: () => true,
    );
    expect(delegate.actions, [JamAction.seek]);
    verify(() => player.seek(roomPosition)).called(1);
    verify(() => player.play()).called(1);
    playerStates.add(PlayerState(true, ProcessingState.ready));
    playerStates.add(PlayerState(true, ProcessingState.completed));
    playerStates.add(PlayerState(false, ProcessingState.completed));
    verify(
      () => listenBrainz.complete(
        any(
          that: isA<Track>().having(
            (track) => track.id,
            'track ID',
            jamTrack.id,
          ),
        ),
        duration: const Duration(seconds: 23),
        position: soloPosition,
      ),
    ).called(1);

    await handler.followJam(
      delegate,
      'new',
      position: roomPosition,
      seek: false,
      playing: true,
      replay: true,
      stillCurrent: () => true,
    );
    verify(() => player.seek(roomPosition)).called(1);
    playerStates.add(PlayerState(true, ProcessingState.ready));
    playerStates.add(PlayerState(true, ProcessingState.completed));
    verify(
      () => recents.recordPlayback(
        jamTrack.id,
        soloPosition.inMilliseconds,
        true,
      ),
    ).called(2);

    final saved = await database.select(database.playbackStates).getSingle();
    expect(saved.currentTrackId, solo.id);
    expect(saved.positionMs, soloPosition.inMilliseconds);

    const cachedPath = '/cached-jam-track.webm';
    when(() => cache.getCachedAudioFile(jamTrack.id))
        .thenAnswer((_) async => File(cachedPath));
    when(() => player.setFilePath(cachedPath, initialPosition: roomPosition))
        .thenAnswer((_) async => const Duration(seconds: 23));
    await handler.prepareJamTrack(
      delegate,
      'cached',
      jamTrack,
      position: roomPosition,
      stillCurrent: () => true,
    );
    verify(() => player.setFilePath(cachedPath, initialPosition: roomPosition))
        .called(1);
    expect(resolves, 2);

    await handler.endJam(delegate);
    expect(handler.currentSnapshot.currentTrack?.id, solo.id);
    expect(handler.currentSnapshot.shuffleMode, isFalse);
    expect(handler.currentSnapshot.repeatMode, AudioRepeatMode.off);
    expect(handler.currentSnapshot.queue.map((track) => track.id), [
      solo.id,
      jamTrack.id,
    ]);
    expect(handler.currentSnapshot.isPlaying, isFalse);
    expect(handler.currentSnapshot.position, soloPosition);

    await handler.loadAndPlayTrack(solo, queue: [solo, jamTrack]);
    when(() => player.playing).thenReturn(true);
    playerStates.add(PlayerState(true, ProcessingState.ready));
    final queueBeforeHosting = handler.currentSnapshot.queueItems;
    final createdRoom = JamSnapshot.fromJson({
      'clockEpoch': 'clock',
      'revision': 1,
      'playbackRevision': 1,
      'active': {
        'transitionId': 'start',
        'entryId': 'seed',
        'videoId': videoId,
        'effectiveAtServerMs': 1000,
        'positionMs': soloPosition.inMilliseconds,
        'playing': true,
        'durationMs': solo.durationMs,
      },
      'queue': [],
      'members': [],
    });
    clearInteractions(player);
    expect(await handler.beginJam(delegate, createdRoom: createdRoom), isTrue);
    await handler.followJam(
      delegate,
      'seed',
      position: soloPosition,
      seek: false,
      playing: true,
      stillCurrent: () => true,
    );
    expect(handler.currentSnapshot.currentTrack?.id, solo.id);
    expect(handler.currentSnapshot.isPlaying, isTrue);
    expect(handler.currentSnapshot.queueItems, queueBeforeHosting);
    verifyNever(() => player.pause());
    verifyNever(() => player.stop());
    verifyNever(() => player.play());
    verifyNever(
      () =>
          player.setUrl(any(), initialPosition: any(named: 'initialPosition')),
    );
    await handler.endJam(delegate);
  });
}
