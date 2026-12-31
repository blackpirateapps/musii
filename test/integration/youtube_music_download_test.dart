import 'dart:async';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:musii/core/database/app_database.dart';
import 'package:musii/core/constants/app_constants.dart';
import 'package:musii/core/filesystem/app_file_system.dart';
import 'package:musii/core/storage/secure_credential_store.dart';
import 'package:musii/features/cache/data/repositories/cache_repository_impl.dart';
import 'package:musii/features/google_drive/domain/entities/drive_item.dart';
import 'package:musii/features/library/domain/entities/music_entities.dart';
import 'package:musii/features/settings/data/repositories/settings_repository_impl.dart';
import 'package:musii/features/youtube_music/data/youtube_music_account_repository.dart';
import 'package:musii/features/youtube_music/data/youtube_music_client.dart';
import 'package:musii/features/youtube_music/data/youtube_music_repository.dart';

class _Drive extends Mock implements GoogleDriveRepository {}

class _Catalog extends Mock implements YouTubeMusicClient {}

void main() {
  final fs = AppFileSystem.instance;
  late Directory folder;
  setUpAll(() async {
    folder = await Directory.systemTemp.createTemp('musii_download_test_');
    await fs.initialize(baseDir: folder);
  });
  tearDown(() async {
    await for (final file in fs.audioCacheDir.list()) {
      await file.delete();
    }
  });
  tearDownAll(() => folder.delete(recursive: true));

  test(
    'stream cache evicts old audio and preserves offline downloads',
    () async {
      final database = AppDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      final settings = SettingsRepositoryImpl(database: database);
      const budget = AppAudioConstants.minCacheSizeBytes;
      await settings.setCacheLimitBytes(budget);

      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => server.close(force: true));
      var requests = 0;
      server.listen((request) async {
        requests++;
        request.response
          ..headers.contentType = ContentType('audio', 'webm')
          ..add([1, 2, 3, 4, 5]);
        await request.response.close();
      });
      final YouTubeAudioStream audio = (
        uri: Uri.http('127.0.0.1:${server.port}', '/audio'),
        format: 'webm',
        fileSize: 5,
        bitrate: null,
        channels: null,
        sampleRate: null,
      );
      final client = _Catalog();
      final catalog = YouTubeMusicRepository(
        database,
        client,
        YouTubeMusicAccountRepository(InMemoryCredentialStore(), client),
      );
      final cache = CacheRepositoryImpl(
        database: database,
        driveRepository: _Drive(),
        youtubeMusic: client,
        fileSystem: fs,
      );
      final tracks = List.generate(8, (index) {
        final videoId = 'cacheTEST0$index';
        return Track(
          id: 'youtube_$videoId',
          youtubeVideoId: videoId,
          sourceId: 'source_youtube_music',
          title: 'Song $index',
          normalizedTitle: 'song $index',
        );
      });
      await catalog.saveTracks(tracks);
      for (final (index, track) in tracks.take(7).indexed) {
        cache.setCurrentlyPlayingTrackId(track.id);
        await cache.cacheYouTubeStream(track, audio);
        if (index == 0) {
          expect((await cache.pinTrackOffline(track.id)).isSuccess, isTrue);
        }
      }
      expect(requests, 7);
      expect(await cache.getOfflinePinnedCount(), 1);
      expect(await cache.isTrackCached(tracks[0].id), isTrue);
      expect(await cache.isTrackCached(tracks[1].id), isFalse);
      expect(await cache.isTrackCached(tracks[2].id), isTrue);

      final offlineFile = (await cache.getCachedAudioFile(tracks[0].id))!;
      final offlineWriter = await offlineFile.open(mode: FileMode.append);
      await offlineWriter.truncate(budget);
      await offlineWriter.close();
      await database.customStatement(
        'UPDATE cache_entries SET file_size = ? WHERE track_id = ?',
        [budget, tracks[0].id],
      );
      final largeFile = (await cache.getCachedAudioFile(tracks[6].id))!;
      final writer = await largeFile.open(mode: FileMode.append);
      await writer.truncate(budget);
      await writer.close();
      await database.customStatement(
        'UPDATE cache_entries SET last_accessed_at = 1, file_size = ? '
        'WHERE track_id = ?',
        [budget, tracks[6].id],
      );
      cache.setCurrentlyPlayingTrackId(tracks[7].id);
      await cache.cacheYouTubeStream(tracks[7], audio);

      expect(await largeFile.exists(), isFalse);
      expect(
        await cache.getTotalCacheSize() - await offlineFile.length(),
        lessThanOrEqualTo(budget),
      );
      expect(await cache.isTrackCached(tracks[0].id), isTrue);
      expect(await cache.isTrackCached(tracks[7].id), isTrue);
      expect(await cache.getOfflinePinnedCount(), 1);
    },
  );

  test(
    'Jam keeps five songs ahead and evicts old audio within the byte limit',
    () async {
      final database = AppDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      Future<void> setBudget(int bytes) => database.customStatement(
        'INSERT OR REPLACE INTO app_settings (key, value) VALUES (?, ?)',
        ['cache_limit_bytes', '$bytes'],
      );
      await setBudget(14);
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => server.close(force: true));
      final started = Completer<void>();
      final finishResponse = Completer<void>();
      var holdOldTrack = false;
      server.listen((request) async {
        if (holdOldTrack && request.uri.path.endsWith('1')) {
          started.complete();
          await finishResponse.future;
        }
        request.response
          ..headers.contentType = ContentType('audio', 'webm')
          ..add([1, 2]);
        await request.response.close();
      });
      final client = _Catalog();
      YouTubeAudioStream audio(String videoId) => (
        uri: Uri.http('127.0.0.1:${server.port}', '/$videoId'),
        format: 'webm',
        fileSize: 2,
        bitrate: null,
        channels: null,
        sampleRate: null,
      );
      when(() => client.resolveAudio(any())).thenAnswer(
        (call) async => audio(call.positionalArguments.single as String),
      );
      final catalog = YouTubeMusicRepository(
        database,
        client,
        YouTubeMusicAccountRepository(InMemoryCredentialStore(), client),
      );
      final cache = CacheRepositoryImpl(
        database: database,
        driveRepository: _Drive(),
        youtubeMusic: client,
        fileSystem: fs,
      );
      final tracks = List.generate(
        10,
        (index) => Track(
          id: 'youtube_jamCACHE00$index',
          youtubeVideoId: 'jamCACHE00$index',
          sourceId: 'source_youtube_music',
          title: 'Song $index',
          normalizedTitle: 'song $index',
        ),
      );
      await catalog.saveTracks(tracks);
      for (final index in [1, 2, 0]) {
        final track = tracks[index];
        await cache.cacheYouTubeStream(track, audio(track.youtubeVideoId!));
      }
      expect((await cache.pinTrackOffline(tracks[9].id)).isSuccess, isTrue);
      cache.setCurrentlyPlayingTrackId(tracks[0].id);
      void setWindow(List<int> indexes) => cache.setJamCacheWindow([
        tracks[0].id,
        for (final index in indexes) tracks[index].id,
      ]);
      Future<List<int>> cachedIndexes() async => [
        for (final (index, track) in tracks.indexed)
          if (await cache.isTrackCached(track.id)) index,
      ];

      const upcoming = [3, 4, 5, 6, 7];
      setWindow(upcoming);
      for (final index in upcoming) {
        await cache.cacheUpcomingJamTrack(tracks[index]);
      }
      expect(await cachedIndexes(), [0, 2, 3, 4, 5, 6, 7, 9]);

      await database.customStatement(
        'UPDATE cache_entries SET last_accessed_at = 1 WHERE track_id = ?',
        [tracks[4].id],
      );
      setWindow([8, 4, 5, 6, 7]);
      await cache.cacheUpcomingJamTrack(tracks[8]);
      expect(await cachedIndexes(), [0, 3, 4, 5, 6, 7, 8, 9]);

      holdOldTrack = true;
      setWindow([1, 8, 4, 5, 6]);
      final removed = cache.cacheUpcomingJamTrack(tracks[1]);
      await started.future.timeout(const Duration(seconds: 3));
      setWindow([]);
      holdOldTrack = false;
      finishResponse.complete();
      await removed;
      expect(await cachedIndexes(), [0, 3, 4, 5, 6, 7, 8, 9]);
      expect(await fs.audioCacheDir.list().length, 8);

      await cache.getCachedAudioFile(tracks[8].id);
      await setBudget(4);
      await cache.evictLruCache();
      setWindow([8, 1]);
      await cache.cacheUpcomingJamTrack(tracks[1]);
      expect(await cachedIndexes(), [0, 8, 9]);
    },
  );

  test(
    'YouTube download retries incomplete audio and pins only a complete file',
    () async {
      final database = AppDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => server.close(force: true));
      final requests = <String?>[];
      var incomplete = true;
      server.listen((request) async {
        final range = request.headers.value(HttpHeaders.rangeHeader);
        requests.add(range);
        final response = request.response
          ..statusCode = HttpStatus.partialContent;
        response.headers.contentType = ContentType('audio', 'webm');
        final first = range == 'bytes=0-1048575';
        // A server may return fewer bytes than the requested range.
        response.headers.set(
          'content-range',
          first ? 'bytes 0-2/5' : 'bytes 3-4/5',
        );
        response.add(first ? (incomplete ? [1, 2] : [1, 2, 3]) : [4, 5]);
        await response.close();
      });

      const videoId = 'dQw4w9WgXcQ';
      const track = Track(
        id: 'youtube_$videoId',
        youtubeVideoId: videoId,
        sourceId: 'source_youtube_music',
        title: 'Song',
        normalizedTitle: 'song',
      );
      final drive = _Drive();
      final client = _Catalog();
      when(() => client.resolveAudio(videoId)).thenAnswer(
        (_) async => (
          uri: Uri.http('127.0.0.1:${server.port}', '/audio'),
          format: 'webm',
          fileSize: 5,
          bitrate: 128000,
          channels: 2,
          sampleRate: 48000,
        ),
      );
      final catalog = YouTubeMusicRepository(
        database,
        client,
        YouTubeMusicAccountRepository(InMemoryCredentialStore(), client),
      );
      await catalog.saveTracks([track]);
      CacheRepositoryImpl repository() => CacheRepositoryImpl(
        database: database,
        driveRepository: drive,
        youtubeMusic: client,
        fileSystem: fs,
      );
      final cache = repository();
      expect((await cache.pinTrackOffline(track.id)).isFailure, isTrue);
      expect(await cache.isTrackCached(track.id), isFalse);
      expect(await cache.getOfflinePinnedCount(), 0);
      expect(await fs.audioCacheDir.list().toList(), isEmpty);

      incomplete = false;
      final results = await Future.wait([
        cache.pinTrackOffline(track.id),
        cache.pinTrackOffline(track.id),
      ]);
      expect(results.map((result) => result.failureOrNull), [null, null]);
      expect(requests, [
        'bytes=0-1048575',
        'bytes=0-1048575',
        'bytes=3-1048578',
      ]);
      await cache.clearCache();
      final reopened = repository();
      final localFile = await reopened.getCachedAudioFile(track.id);
      expect(await localFile?.readAsBytes(), [1, 2, 3, 4, 5]);
      expect(await reopened.getOfflinePinnedCount(), 1);
      expect(await reopened.watchOfflineDownloads().first, [
        (trackId: track.id, title: track.title, artist: null, bytes: 5),
      ]);
      expect((await reopened.unpinTrackOffline(track.id)).isSuccess, isTrue);
      expect(await reopened.watchOfflineDownloads().first, isEmpty);
      expect(await reopened.getCachedAudioFile(track.id), isNull);
      expect(await localFile?.exists(), isFalse);
      verifyZeroInteractions(drive);
    },
  );
}
