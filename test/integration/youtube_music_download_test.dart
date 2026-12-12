import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:musii/core/database/app_database.dart';
import 'package:musii/core/filesystem/app_file_system.dart';
import 'package:musii/core/storage/secure_credential_store.dart';
import 'package:musii/features/cache/data/repositories/cache_repository_impl.dart';
import 'package:musii/features/google_drive/domain/entities/drive_item.dart';
import 'package:musii/features/library/domain/entities/music_entities.dart';
import 'package:musii/features/youtube_music/data/youtube_music_account_repository.dart';
import 'package:musii/features/youtube_music/data/youtube_music_client.dart';
import 'package:musii/features/youtube_music/data/youtube_music_repository.dart';

class _Drive extends Mock implements GoogleDriveRepository {}

class _Catalog extends Mock implements YouTubeMusicClient {}

void main() {
  test(
    'YouTube download retries incomplete audio and pins only a complete file',
    () async {
      final folder = await Directory.systemTemp.createTemp(
        'musii_download_test_',
      );
      addTearDown(() => folder.delete(recursive: true));
      final fs = AppFileSystem.instance;
      await fs.initialize(baseDir: folder);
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
      expect((await reopened.unpinTrackOffline(track.id)).isSuccess, isTrue);
      expect(await reopened.getCachedAudioFile(track.id), isNull);
      expect(await localFile?.exists(), isFalse);
      verifyZeroInteractions(drive);
    },
  );
}
