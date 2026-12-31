import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:drift/drift.dart';

import '../../../../core/database/app_database.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/filesystem/app_file_system.dart';
import '../../../../core/logging/app_logger.dart';
import '../../../../core/result/result.dart';
import '../../../google_drive/domain/entities/drive_item.dart';
import '../../../library/domain/entities/music_entities.dart';
import '../../../settings/data/repositories/settings_repository_impl.dart';
import '../../../youtube_music/data/youtube_music_client.dart';
import '../../../youtube_music/domain/youtube_music_link.dart';
import '../youtube_audio_download.dart';
import '../../domain/entities/cache_entry.dart'
    show CacheRepository, OfflineDownload;

class CacheRepositoryImpl implements CacheRepository {
  final AppDatabase _database;
  final GoogleDriveRepository _driveRepository;
  final AppFileSystem _fileSystem;
  final SettingsRepositoryImpl _settings;
  final YouTubeMusicClient _youtubeMusic;

  static const _youtubeCacheLimit = 5;

  String? _currentlyPlayingTrackId;
  List<String>? _jamCacheWindow;
  final _pendingOfflineRemovals = <String>{};
  final Map<String, StreamController<double?>> _progressControllers = {};
  final Map<String, Future<Result<File, AppFailure>>> _inFlightDownloads = {};
  final Map<String, _YouTubeDownload> _youtubeDownloads = {};

  CacheRepositoryImpl({
    required AppDatabase database,
    required GoogleDriveRepository driveRepository,
    AppFileSystem? fileSystem,
    YouTubeMusicClient youtubeMusic = const YouTubeMusicClient(),
  }) : _database = database,
       _driveRepository = driveRepository,
       _fileSystem = fileSystem ?? AppFileSystem.instance,
       _settings = SettingsRepositoryImpl(database: database),
       _youtubeMusic = youtubeMusic;

  @override
  void setCurrentlyPlayingTrackId(String? trackId) {
    final previous = _currentlyPlayingTrackId;
    _currentlyPlayingTrackId = trackId;
    if (previous != null &&
        previous != trackId &&
        _pendingOfflineRemovals.remove(previous)) {
      unawaited(_removeReleasedDownload(previous));
    }
  }

  Future<void> _removeReleasedDownload(String trackId) async {
    try {
      final removed = await _database.transaction(() async {
        final entry =
            await (_database.select(_database.cacheEntries)..where(
                  (row) =>
                      row.trackId.equals(trackId) &
                      row.isPinnedOffline.equals(false) &
                      row.state.equals('cached'),
                ))
                .getSingleOrNull();
        if (entry == null) return false;
        if (trackId == _currentlyPlayingTrackId) {
          _pendingOfflineRemovals.add(trackId);
          return false;
        }
        await _discardEntry(entry);
        return true;
      });
      if (removed) await _removeUnreferencedAudio();
    } catch (error) {
      AppLogger.warning(
        LogCategory.cache,
        'Could not remove released download',
        error,
      );
    }
  }

  Future<TrackRow?> _findTrack(String trackId) => (_database.select(
    _database.tracks,
  )..where((row) => row.id.equals(trackId))).getSingleOrNull();

  @override
  Future<bool> isTrackCached(String trackId) async =>
      await _cachedAudioFile(trackId, touch: false) != null;

  @override
  Future<File?> getCachedAudioFile(String trackId) =>
      _cachedAudioFile(trackId, touch: true);

  Future<File?> _cachedAudioFile(String trackId, {required bool touch}) =>
      _database.transaction(() async {
        final track = await _findTrack(trackId);
        if (track == null) return null;
        final entry = await (_database.select(
          _database.cacheEntries,
        )..where((row) => row.trackId.equals(trackId))).getSingleOrNull();
        if (entry == null ||
            entry.state != 'cached' ||
            (entry.driveVersion != null &&
                entry.driveVersion != track.driveAudioVersion)) {
          return null;
        }
        final file = File(entry.localPath);
        final stat = await file.stat();
        if (stat.type != FileSystemEntityType.file) return null;
        if (track.youtubeVideoId != null &&
            (entry.fileSize <= 0 || stat.size != entry.fileSize)) {
          return null;
        }
        if (touch) {
          await (_database.update(
            _database.cacheEntries,
          )..where((row) => row.trackId.equals(trackId))).write(
            CacheEntriesCompanion(lastAccessedAt: Value(DateTime.now())),
          );
        }
        return file;
      });

  @override
  Stream<double?> watchDownloadProgress(String trackId) {
    return _progressControllers
        .putIfAbsent(trackId, () => StreamController<double?>.broadcast())
        .stream;
  }

  void _emitProgress(String trackId, double? progress) {
    if (_progressControllers.containsKey(trackId)) {
      _progressControllers[trackId]!.add(progress);
    }
  }

  @override
  Future<Result<File, AppFailure>> getOrDownloadTrack(
    Track track, {
    void Function(double progress)? onProgress,
  }) async {
    if (track.driveFileId == null && track.youtubeVideoId == null) {
      return const Result.failure(
        CacheFailure('This track has no downloadable audio source.'),
      );
    }
    final videoId = track.youtubeVideoId;
    if (videoId != null) {
      return _getYouTubeAudio(
        track.id,
        videoId,
        pin: true,
        onProgress: onProgress,
      );
    }
    final existingFuture = _inFlightDownloads[track.id];
    if (existingFuture != null) {
      return existingFuture;
    }

    final future = _executeGetOrDownloadTrack(track, onProgress: onProgress);
    _inFlightDownloads[track.id] = future;
    try {
      return await future;
    } finally {
      unawaited(_inFlightDownloads.remove(track.id));
    }
  }

  Future<Result<File, AppFailure>> _executeGetOrDownloadTrack(
    Track track, {
    void Function(double progress)? onProgress,
  }) async {
    File? partialFile;
    try {
      final existing = await getCachedAudioFile(track.id);
      if (existing != null) return Result.success(existing);

      final reservation = await _database.transaction(() async {
        final latest = await _findTrack(track.id);
        final driveId = latest?.driveFileId;
        if (latest == null || driveId == null) return null;
        final extension = latest.format?.toLowerCase() ?? 'mp3';
        final target = _fileSystem.getAudioCacheFile(track.id, extension);
        final version = latest.driveAudioVersion;
        await _database
            .into(_database.cacheEntries)
            .insertOnConflictUpdate(
              CacheEntriesCompanion.insert(
                id: track.id,
                trackId: track.id,
                driveFileId: driveId,
                localPath: target.path,
                fileSize: latest.fileSize,
                state: 'downloading',
                lastAccessedAt: DateTime.now(),
                driveVersion: Value(version),
                isPinnedOffline: Value(latest.isPinnedOffline),
              ),
            );
        return (driveId, target, version, latest.driveMd5Checksum);
      });
      if (reservation == null) {
        return const Result.failure(
          CacheFailure('Track is no longer in the library.'),
        );
      }
      final (driveId, target, version, checksum) = reservation;
      final staging = File(
        '${target.path}.${DateTime.now().microsecondsSinceEpoch}.partial',
      );
      partialFile = staging;

      _emitProgress(track.id, 0);
      final download = await _driveRepository.downloadFile(
        fileId: driveId,
        destinationFile: staging,
        onProgress: (received, total) {
          final progress = total > 0 ? received / total : 0.0;
          onProgress?.call(progress);
          _emitProgress(track.id, progress);
        },
      );
      var failure = download.failureOrNull;
      if (failure == null &&
          !await AppFileSystem.matchesMd5(staging, checksum)) {
        failure = const CacheFailure(
          'Downloaded audio failed its checksum. Try again.',
        );
      }
      if (failure != null) {
        await (_database.update(_database.cacheEntries)..where(
              (row) =>
                  row.trackId.equals(track.id) &
                  row.driveVersion.equals(version) &
                  row.state.equals('downloading'),
            ))
            .write(
              const CacheEntriesCompanion(
                fileSize: Value(0),
                state: Value('failed'),
              ),
            );
        return Result.failure(failure);
      }

      final committed = await _database.transaction(() async {
        final latest = await _findTrack(track.id);
        if (latest == null || latest.driveAudioVersion != version) return false;
        final entry =
            await (_database.select(_database.cacheEntries)..where(
                  (row) =>
                      row.trackId.equals(track.id) &
                      row.driveVersion.equals(version),
                ))
                .getSingleOrNull();
        if (entry == null) return false;
        final size = await staging.length();
        if (!latest.isPinnedOffline) {
          final limit = await _settings.getCacheLimitBytes();
          await _evictTo(math.max(0, limit - size));
        }
        await staging.rename(target.path);
        await (_database.update(
          _database.cacheEntries,
        )..where((row) => row.trackId.equals(track.id))).write(
          CacheEntriesCompanion(
            fileSize: Value(size),
            state: const Value('cached'),
            downloadedAt: Value(DateTime.now()),
            lastAccessedAt: Value(DateTime.now()),
            isPinnedOffline: Value(latest.isPinnedOffline),
          ),
        );
        await (_database.update(
          _database.tracks,
        )..where((row) => row.id.equals(track.id))).write(
          TracksCompanion(
            isCached: const Value(true),
            localPath: Value(target.path),
          ),
        );
        return true;
      });
      if (!committed) {
        return const Result.failure(
          CacheFailure('Track changed while downloading. Try again.'),
        );
      }
      await _removeUnreferencedAudio();
      _emitProgress(track.id, 1.0);
      return Result.success(target);
    } catch (e, st) {
      AppLogger.error(
        LogCategory.cache,
        'Error caching track ${track.id}',
        e,
        st,
      );
      return Result.failure(
        CacheFailure('Failed to cache track: ${track.title}', cause: e),
      );
    } finally {
      _emitProgress(track.id, null);
      if (partialFile != null) {
        try {
          if (await partialFile.exists()) await partialFile.delete();
        } on FileSystemException catch (error) {
          AppLogger.warning(
            LogCategory.cache,
            'Could not remove partial audio',
            error,
          );
        }
      }
    }
  }

  @override
  Future<void> cacheYouTubeStream(Track track, YouTubeAudioStream audio) async {
    final videoId = track.youtubeVideoId;
    if (videoId == null) return;
    await _getYouTubeAudio(track.id, videoId, pin: false, audio: audio);
  }

  @override
  void setJamCacheWindow(List<String>? trackIds) => _jamCacheWindow = trackIds;

  @override
  Future<void> cacheUpcomingJamTrack(Track track) async {
    final videoId = track.youtubeVideoId;
    if (videoId == null || _jamCacheWindow?.contains(track.id) != true) return;
    await _getYouTubeAudio(track.id, videoId, pin: false, upcoming: true);
  }

  Future<Result<File, AppFailure>> _getYouTubeAudio(
    String trackId,
    String videoId, {
    required bool pin,
    bool upcoming = false,
    YouTubeAudioStream? audio,
    void Function(double)? onProgress,
  }) async {
    final pending = _youtubeDownloads.putIfAbsent(trackId, () {
      final download = _YouTubeDownload();
      download.result =
          _downloadYouTube(
            trackId,
            videoId,
            download,
            resolved: audio,
          ).whenComplete(() {
            _youtubeDownloads.remove(trackId);
          });
      return download;
    });
    if (pin) pending.pin = true;
    if (!upcoming && !pin) pending.forPlayback = true;
    if (onProgress != null) pending.listeners.add(onProgress);

    try {
      final result = await pending.result;
      if (!pin || result.isFailure) return result;
      return await _database.transaction(() async {
        final track = await _findTrack(trackId);
        if (track?.youtubeVideoId != videoId ||
            await _cachedAudioFile(trackId, touch: false) == null) {
          return const Result.failure(
            CacheFailure('Offline audio is unavailable. Try again.'),
          );
        }
        // A manual download may join while the cache transaction is finishing.
        if (!track!.isPinnedOffline) await _setPinned(trackId, true);
        return result;
      });
    } catch (_) {
      return const Result.failure(
        CacheFailure('Could not save YouTube audio. Try again.'),
      );
    } finally {
      if (onProgress != null) pending.listeners.remove(onProgress);
    }
  }

  Future<Result<File, AppFailure>> _downloadYouTube(
    String trackId,
    String videoId,
    _YouTubeDownload pending, {
    YouTubeAudioStream? resolved,
  }) async {
    File? staging;
    bool stillNeeded() =>
        pending.pin ||
        pending.forPlayback ||
        _jamCacheWindow?.contains(trackId) == true;
    const noLongerNeeded = CacheFailure('The Jam queue changed.');
    try {
      if (!isYouTubeVideoId(videoId) ||
          trackId != 'youtube_$videoId' ||
          (await _findTrack(trackId))?.youtubeVideoId != videoId) {
        return const Result.failure(
          CacheFailure('Track is no longer in the library.'),
        );
      }
      final existing = await _database.transaction(() async {
        final file = await _cachedAudioFile(trackId, touch: true);
        if (file != null && pending.pin) await _setPinned(trackId, true);
        return file;
      });
      if (existing != null) return Result.success(existing);
      if (!stillNeeded()) return const Result.failure(noLongerNeeded);

      void progress(double value) {
        for (final listener in pending.listeners) {
          listener(value);
        }
        _emitProgress(trackId, value);
      }

      progress(0);
      final audio = resolved ?? await _youtubeMusic.resolveAudio(videoId);
      if (!stillNeeded()) return const Result.failure(noLongerNeeded);
      final format = audio.format;
      if (format != 'm4a' && format != 'webm') {
        return const Result.failure(
          CacheFailure('No supported YouTube audio format is available.'),
        );
      }
      final target = _fileSystem.getAudioCacheFile(trackId, format!);
      staging = _fileSystem.getPartialAudioCacheFile(trackId, format);
      final size = await downloadYouTubeAudio(
        audio,
        staging,
        progress,
        stillNeeded: stillNeeded,
      );

      await _database.transaction(() async {
        if ((await _findTrack(trackId))?.youtubeVideoId != videoId) {
          throw const CacheFailure(
            'Track changed while downloading. Try again.',
          );
        }
        final pinned = pending.pin;
        if (!pinned) {
          final budget = await _settings.getCacheLimitBytes() - size;
          final jamWindow = _jamCacheWindow;
          if (!stillNeeded()) throw noLongerNeeded;
          if (budget < 0 ||
              await _evictTo(
                    budget,
                    replacingTrackId: trackId,
                    jamWindow: jamWindow ?? const [],
                  ) >
                  budget) {
            throw const CacheFailure('The automatic audio cache is full.');
          }
          if (jamWindow == null) {
            await _trimYouTubeCache(
              limit: _youtubeCacheLimit - 1,
              incomingTrackId: trackId,
            );
          }
          if (!stillNeeded()) throw noLongerNeeded;
        }
        await staging!.rename(target.path);
        final now = DateTime.now();
        await _database
            .into(_database.cacheEntries)
            .insertOnConflictUpdate(
              CacheEntriesCompanion.insert(
                id: trackId,
                trackId: trackId,
                // The shared cache schema requires this legacy Drive column.
                driveFileId: '',
                localPath: target.path,
                fileSize: size,
                state: 'cached',
                isPinnedOffline: Value(pinned),
                downloadedAt: Value(now),
                lastAccessedAt: now,
              ),
            );
        await (_database.update(
          _database.tracks,
        )..where((row) => row.id.equals(trackId))).write(
          TracksCompanion(
            isCached: const Value(true),
            isPinnedOffline: Value(pinned),
            localPath: Value(target.path),
            format: Value(format),
            fileSize: Value(size),
            bitrate: Value(audio.bitrate),
            sampleRate: Value(audio.sampleRate),
            channels: Value(audio.channels),
          ),
        );
      });
      await _removeUnreferencedAudio();
      progress(1);
      return Result.success(target);
    } on AppFailure catch (failure) {
      return Result.failure(failure);
    } catch (_) {
      return const Result.failure(
        CacheFailure('Could not save YouTube audio. Try again.'),
      );
    } finally {
      _emitProgress(trackId, null);
      try {
        if (staging != null && await staging.exists()) await staging.delete();
      } on FileSystemException catch (error) {
        AppLogger.warning(
          LogCategory.cache,
          'Could not remove partial audio',
          error,
        );
      }
    }
  }

  Future<void> _removeUnreferencedAudio() => _database.transaction(() async {
    final entries = await _database.select(_database.cacheEntries).get();
    await _fileSystem.removeUnreferencedAudio(
      entries.map((entry) => entry.localPath).toSet(),
    );
  });

  @override
  Future<Result<void, AppFailure>> pinTrackOffline(String trackId) async {
    try {
      final row = await _findTrack(trackId);
      if (row == null) {
        return const Result.failure(
          CacheFailure('Track is no longer in the library.'),
        );
      }
      final downloaded = await getOrDownloadTrack(
        Track(
          id: row.id,
          driveFileId: row.driveFileId,
          youtubeVideoId: row.youtubeVideoId,
          sourceId: row.sourceId,
          title: row.title,
          normalizedTitle: row.normalizedTitle,
          format: row.format,
          fileSize: row.fileSize,
        ),
      );
      if (downloaded.isFailure) {
        return Result.failure(downloaded.failureOrNull!);
      }
      if (row.youtubeVideoId != null) return const Result.success(null);
      return await _database.transaction(() async {
        if (await _cachedAudioFile(trackId, touch: false) == null) {
          return const Result.failure(
            CacheFailure('Offline audio is unavailable. Try again.'),
          );
        }
        await _setPinned(trackId, true);
        return const Result.success(null);
      });
    } catch (e) {
      return Result.failure(
        CacheFailure('Failed to pin track offline', cause: e),
      );
    }
  }

  @override
  Future<Result<void, AppFailure>> unpinTrackOffline(String trackId) async {
    try {
      final removed = await _database.transaction(() async {
        final track = await _findTrack(trackId);
        if (track?.isPinnedOffline != true) return false;
        await _setPinned(trackId, false);
        final entry = await (_database.select(
          _database.cacheEntries,
        )..where((row) => row.trackId.equals(trackId))).getSingleOrNull();
        if (entry == null) return false;
        if (trackId == _currentlyPlayingTrackId) {
          _pendingOfflineRemovals.add(trackId);
          return false;
        }
        await _discardEntry(entry);
        return true;
      });
      if (removed) await _removeUnreferencedAudio();
      return const Result.success(null);
    } catch (e) {
      return Result.failure(
        CacheFailure('Failed to unpin track offline', cause: e),
      );
    }
  }

  Future<void> _setPinned(String trackId, bool pinned) async {
    await (_database.update(_database.tracks)
          ..where((tbl) => tbl.id.equals(trackId)))
        .write(TracksCompanion(isPinnedOffline: Value(pinned)));
    await (_database.update(_database.cacheEntries)
          ..where((tbl) => tbl.trackId.equals(trackId)))
        .write(CacheEntriesCompanion(isPinnedOffline: Value(pinned)));
  }

  @override
  Future<Result<void, AppFailure>> evictLruCache({int? targetSizeBytes}) async {
    try {
      final limit = targetSizeBytes ?? await _settings.getCacheLimitBytes();
      await _database.transaction(() async {
        await _removeUnreferencedAudio();
        await _evictTo(limit);
      });
      await _removeUnreferencedAudio();
      return const Result.success(null);
    } catch (e) {
      AppLogger.error(LogCategory.cache, 'Error during LRU eviction', e);
      return Result.failure(
        CacheFailure('Cache eviction encountered an error', cause: e),
      );
    }
  }

  Future<int> _evictTo(
    int maxAllowedBytes, {
    String? replacingTrackId,
    List<String> jamWindow = const [],
  }) async {
    final candidates =
        await (_database.select(_database.cacheEntries)
              ..where(
                (tbl) =>
                    tbl.isPinnedOffline.equals(false) &
                    tbl.state.equals('cached'),
              )
              ..orderBy([
                (tbl) => OrderingTerm.asc(tbl.lastAccessedAt),
                (tbl) => OrderingTerm.asc(tbl.downloadedAt),
                (tbl) => OrderingTerm.asc(tbl.rowId),
              ]))
            .get();

    final sizes = <CacheEntry, int>{};
    var currentTotal = 0;
    for (final entry in candidates) {
      if (entry.trackId == replacingTrackId) continue;
      final stat = await FileStat.stat(entry.localPath);
      final size = stat.type == FileSystemEntityType.file ? stat.size : 0;
      sizes[entry] = size;
      currentTotal += size;
    }
    if (currentTotal <= maxAllowedBytes) return currentTotal;

    final priority = replacingTrackId == null
        ? -1
        : jamWindow.indexOf(replacingTrackId);
    final protected = jamWindow
        .take(priority < 0 ? jamWindow.length : priority)
        .toSet();
    final upcoming = jamWindow.toSet();
    final oldestFirst = sizes.entries;
    // Keep already cached queue entries when older playback can make room.
    final evictionOrder = upcoming.isEmpty
        ? oldestFirst
        : oldestFirst
              .where((entry) => !upcoming.contains(entry.key.trackId))
              .followedBy(
                oldestFirst.where(
                  (entry) => upcoming.contains(entry.key.trackId),
                ),
              );
    for (final MapEntry(key: entry, value: size) in evictionOrder) {
      if (entry.trackId == _currentlyPlayingTrackId ||
          protected.contains(entry.trackId)) {
        continue;
      }
      await _discardEntry(entry);
      currentTotal -= size;
      if (currentTotal <= maxAllowedBytes) break;
    }
    return currentTotal;
  }

  Future<void> _trimYouTubeCache({
    required int limit,
    String? incomingTrackId,
  }) async {
    final entries = _database.cacheEntries;
    final tracks = _database.tracks;
    final selection =
        _database.select(entries).join([
            innerJoin(
              tracks,
              tracks.id.equalsExp(entries.trackId),
              useColumns: false,
            ),
          ])
          ..where(
            tracks.youtubeVideoId.isNotNull() &
                entries.isPinnedOffline.equals(false) &
                entries.state.equals('cached'),
          )
          ..orderBy([
            OrderingTerm.asc(entries.lastAccessedAt),
            OrderingTerm.asc(entries.downloadedAt),
            OrderingTerm.asc(entries.rowId),
          ]);
    if (incomingTrackId != null) {
      selection.where(entries.trackId.equals(incomingTrackId).not());
    }
    final candidates = await selection
        .map((row) => row.readTable(entries))
        .get();
    var excess = candidates.length - limit;
    for (final entry in candidates) {
      if (excess <= 0) break;
      if (entry.trackId == _currentlyPlayingTrackId) continue;
      await _discardEntry(entry);
      excess--;
    }
  }

  Future<void> _discardEntry(CacheEntry entry) async {
    await (_database.delete(
      _database.cacheEntries,
    )..where((row) => row.id.equals(entry.id))).go();
    await (_database.update(
      _database.tracks,
    )..where((row) => row.id.equals(entry.trackId))).write(
      const TracksCompanion(isCached: Value(false), localPath: Value(null)),
    );
  }

  @override
  Future<Result<void, AppFailure>> clearCache({
    bool includePinned = false,
  }) async {
    try {
      await _database.transaction(() async {
        await _removeUnreferencedAudio();
        var query = _database.select(_database.cacheEntries);
        if (!includePinned) {
          query = query..where((tbl) => tbl.isPinnedOffline.equals(false));
        }

        final entries = await query.get();
        for (final entry in entries) {
          if (entry.trackId == _currentlyPlayingTrackId) continue;

          await (_database.delete(
            _database.cacheEntries,
          )..where((tbl) => tbl.id.equals(entry.id))).go();

          await (_database.update(
            _database.tracks,
          )..where((tbl) => tbl.id.equals(entry.trackId))).write(
            const TracksCompanion(
              isCached: Value(false),
              localPath: Value(null),
            ),
          );
        }
      });
      await _removeUnreferencedAudio();
      return const Result.success(null);
    } catch (e) {
      return Result.failure(CacheFailure('Failed to clear cache', cause: e));
    }
  }

  @override
  Future<int> getTotalCacheSize() async {
    return _fileSystem.getAudioCacheSizeBytes();
  }

  @override
  Future<int> getOfflinePinnedCount() async {
    final count = await (_database.select(
      _database.tracks,
    )..where((tbl) => tbl.isPinnedOffline.equals(true))).get();
    return count.length;
  }

  @override
  Stream<List<OfflineDownload>> watchOfflineDownloads() {
    final tracks = _database.tracks;
    final entries = _database.cacheEntries;
    final query =
        _database.select(entries).join([
            innerJoin(tracks, tracks.id.equalsExp(entries.trackId)),
          ])
          ..where(
            entries.isPinnedOffline.equals(true) &
                entries.state.equals('cached'),
          )
          ..orderBy([
            OrderingTerm.asc(tracks.normalizedTitle),
            OrderingTerm.asc(tracks.id),
          ]);
    return query.watch().asyncMap((rows) async {
      final downloads = <OfflineDownload>[];
      for (final row in rows) {
        final track = row.readTable(tracks);
        final entry = row.readTable(entries);
        final stat = await FileStat.stat(entry.localPath);
        if (stat.type == FileSystemEntityType.file) {
          downloads.add((
            trackId: track.id,
            title: track.title,
            artist: track.artistName,
            bytes: stat.size,
          ));
        }
      }
      return downloads;
    });
  }

  @override
  Stream<int> watchCacheSize() async* {
    yield await getTotalCacheSize();
    yield* _database
        .select(_database.cacheEntries)
        .watch()
        .asyncMap((_) => getTotalCacheSize());
  }
}

class _YouTubeDownload {
  bool pin = false;
  bool forPlayback = false;
  late final Future<Result<File, AppFailure>> result;
  final listeners = <void Function(double)>{};
}
