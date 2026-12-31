import 'dart:async';

import 'package:drift/drift.dart';

import '../../../../core/database/app_database.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/filesystem/app_file_system.dart';
import '../../../../core/result/result.dart';
import '../../../library/domain/entities/music_entities.dart';
import '../../../metadata/domain/services/metadata_normalization_service.dart';
import '../../../youtube_music/data/youtube_music_client.dart';
import '../../domain/entities/playlist.dart';
import '../../domain/repositories/playlist_repository.dart';

class PlaylistRepositoryImpl implements PlaylistRepository {
  final AppDatabase _database;
  final AppFileSystem _fileSystem;
  final YouTubeMusicClient _youtubeMusic;
  final Future<String> Function()? _youtubeMusicCookie;
  final _pendingAdditions = <String, Future<void>>{};

  PlaylistRepositoryImpl({
    required AppDatabase database,
    AppFileSystem? fileSystem,
    YouTubeMusicClient youtubeMusic = const YouTubeMusicClient(),
    Future<String> Function()? youtubeMusicCookie,
  }) : _database = database,
       _fileSystem = fileSystem ?? AppFileSystem.instance,
       _youtubeMusic = youtubeMusic,
       _youtubeMusicCookie = youtubeMusicCookie;

  String? _resolveArtworkPath(String? album, String? artist) {
    if (album == null && artist == null) return null;
    final key = MetadataNormalizationService.computeArtworkKey(album, artist);
    final file = _fileSystem.getArtworkCacheFile(key);
    return file.existsSync() ? file.path : null;
  }

  Track _mapDbTrackToEntity(TrackRow row) {
    return Track(
      id: row.id,
      driveFileId: row.driveFileId,
      youtubeVideoId: row.youtubeVideoId,
      artworkUrl: row.artworkUrl,
      sourceId: row.sourceId,
      title: row.title,
      normalizedTitle: row.normalizedTitle,
      artistId: row.artistId,
      artistName: row.artistName,
      albumId: row.albumId,
      albumName: row.albumName,
      albumArtist: row.albumArtist,
      genre: row.genre,
      trackNumber: row.trackNumber,
      discNumber: row.discNumber,
      year: row.year,
      durationMs: row.durationMs,
      bitrate: row.bitrate,
      sampleRate: row.sampleRate,
      bitDepth: row.bitDepth,
      channels: row.channels,
      format: row.format,
      fileSize: row.fileSize,
      mimeType: row.mimeType,
      driveModifiedAt: row.driveModifiedAt,
      localPath: row.localPath,
      isCached: row.isCached,
      isPinnedOffline: row.isPinnedOffline,
      artworkPath:
          row.artworkPath ??
          (row.driveFileId == null
              ? null
              : _resolveArtworkPath(row.albumName, row.albumArtist) ??
                    _resolveArtworkPath(row.albumName, row.artistName)),
    );
  }

  @override
  Stream<List<Playlist>> watchPlaylists({
    bool driveOnly = false,
    String? artistId,
  }) {
    final playlists = _database.playlists;
    final query = _database.select(playlists)
      ..orderBy([(tbl) => OrderingTerm.desc(tbl.updatedAt)]);
    if (driveOnly || artistId != null) {
      final entries = _database.playlistTracks;
      final tracks = _database.tracks;
      final matchingEntries = _database.selectOnly(entries).join([
        innerJoin(tracks, tracks.id.equalsExp(entries.trackId)),
      ])..addColumns([entries.id]);
      var matches = entries.playlistId.equalsExp(playlists.id);
      if (driveOnly) matches &= tracks.driveFileId.isNotNull();
      if (artistId != null) matches &= tracks.artistId.equals(artistId);
      matchingEntries.where(matches);
      query.where((_) => existsQuery(matchingEntries));
    }
    return query.watch().map((rows) {
      return rows
          .map(
            (r) => Playlist(
              id: r.id,
              name: r.name,
              description: r.description,
              artworkPath: r.artworkPath,
              youtubePlaylistId: r.youtubePlaylistId,
              trackCount: r.trackCount,
              createdAt: r.createdAt,
              updatedAt: r.updatedAt,
            ),
          )
          .toList();
    });
  }

  @override
  Stream<List<Track>> watchPlaylistTracks(String playlistId) =>
      watchPlaylistEntries(playlistId)
          .map((entries) => entries.map((entry) => entry.track).toList());

  @override
  Stream<List<PlaylistEntry>> watchPlaylistEntries(String playlistId) {
    final query =
        _database.select(_database.playlistTracks).join([
            innerJoin(
              _database.tracks,
              _database.tracks.id.equalsExp(_database.playlistTracks.trackId),
            ),
          ])
          ..where(_database.playlistTracks.playlistId.equals(playlistId))
          ..orderBy([OrderingTerm.asc(_database.playlistTracks.sortOrder)]);

    return query.watch().map((rows) {
      return rows
          .map(
            (r) => PlaylistEntry(
              id: r.readTable(_database.playlistTracks).id,
              track: _mapDbTrackToEntity(r.readTable(_database.tracks)),
            ),
          )
          .toList();
    });
  }

  @override
  Future<Result<String, AppFailure>> createPlaylist(
    String name, {
    String? description,
    String? initialTrackId,
    List<String> initialTrackIds = const [],
    bool syncWithYouTubeMusic = false,
  }) async {
    try {
      final title = name.trim();
      if (title.isEmpty) {
        throw const ValidationFailure('Enter a playlist name.');
      }
      final notes = description?.trim();
      var trackIds = [?initialTrackId, ...initialTrackIds];
      String? youtubePlaylistId;
      if (syncWithYouTubeMusic) {
        if (title.contains('<') || title.contains('>')) {
          throw const ValidationFailure(
            'Remove < or > from the playlist name.',
          );
        }
        final videos = <String, String>{};
        for (final trackId in trackIds) {
          videos.putIfAbsent(await _requireVideoId(trackId), () => trackId);
        }
        trackIds = videos.values.toList();
        final cookie = await _requireCookie();
        youtubePlaylistId = videos.length <= 1
            ? await _youtubeMusic.createPrivatePlaylist(
                title,
                description: notes,
                videoId: videos.keys.firstOrNull,
                cookie: cookie,
              )
            : await _youtubeMusic.createPrivatePlaylist(
                title,
                description: notes,
                videoIds: videos.keys.toList(),
                cookie: cookie,
              );
      }
      final id = 'pl_${DateTime.now().microsecondsSinceEpoch}';
      await _database.transaction(() async {
        await _database
            .into(_database.playlists)
            .insert(
              PlaylistsCompanion(
                id: Value(id),
                name: Value(title),
                description: Value(notes),
                youtubePlaylistId: Value(youtubePlaylistId),
                trackCount: const Value(0),
                createdAt: Value(DateTime.now()),
                updatedAt: Value(DateTime.now()),
              ),
            );
        for (final (index, trackId) in trackIds.indexed) {
          await _appendTrack(id, trackId, index);
        }
      });
      return Result.success(id);
    } on AppFailure catch (failure) {
      return Result.failure(failure);
    } catch (e) {
      return Result.failure(
        DatabaseFailure('Failed to create playlist', cause: e),
      );
    }
  }

  @override
  Future<Result<void, AppFailure>> renamePlaylist(
    String playlistId,
    String newName,
  ) async {
    try {
      await (_database.update(
        _database.playlists,
      )..where((tbl) => tbl.id.equals(playlistId))).write(
        PlaylistsCompanion(
          name: Value(newName.trim()),
          updatedAt: Value(DateTime.now()),
        ),
      );
      return const Result.success(null);
    } catch (e) {
      return Result.failure(
        DatabaseFailure('Failed to rename playlist', cause: e),
      );
    }
  }

  @override
  Future<Result<void, AppFailure>> deletePlaylist(String playlistId) async {
    try {
      await _database.transaction(() async {
        await (_database.delete(
          _database.playlistTracks,
        )..where((tbl) => tbl.playlistId.equals(playlistId))).go();
        await (_database.delete(
          _database.playlists,
        )..where((tbl) => tbl.id.equals(playlistId))).go();
      });
      return const Result.success(null);
    } catch (e) {
      return Result.failure(
        DatabaseFailure('Failed to delete playlist', cause: e),
      );
    }
  }

  @override
  Future<Result<void, AppFailure>> addTrackToPlaylist(
    String playlistId,
    String trackId,
  ) => addTracksToPlaylist(playlistId, [trackId]);

  @override
  Future<Result<void, AppFailure>> addTracksToPlaylist(
    String playlistId,
    List<String> trackIds,
  ) async {
    if (trackIds.isEmpty) return const Result.success(null);
    final previous = _pendingAdditions[playlistId];
    final completion = Completer<void>();
    _pendingAdditions[playlistId] = completion.future;
    try {
      await previous;
      final playlist = await (_database.select(
        _database.playlists,
      )..where((row) => row.id.equals(playlistId))).getSingleOrNull();
      if (playlist == null) {
        throw const ValidationFailure(
          'The playlist is no longer in the library.',
        );
      }
      final entries = _database.playlistTracks;
      if (playlist.youtubePlaylistId case final youtubePlaylistId?) {
        final current = await (_database.select(
          entries,
        )..where((row) => row.playlistId.equals(playlistId))).get();
        final addedIds = current.map((row) => row.trackId).toSet();
        final pending = [
          for (final trackId in trackIds)
            if (addedIds.add(trackId))
              (trackId, await _requireVideoId(trackId)),
        ];
        if (pending.isEmpty) return const Result.success(null);
        final cookie = await _requireCookie();
        for (final (trackId, videoId) in pending) {
          await _youtubeMusic.addToPlaylist(
            youtubePlaylistId,
            videoId,
            cookie: cookie,
          );
          await _appendTracks(playlistId, [trackId]);
        }
      } else {
        await _appendTracks(playlistId, trackIds);
      }
      return const Result.success(null);
    } on AppFailure catch (failure) {
      return Result.failure(failure);
    } catch (e) {
      return Result.failure(
        DatabaseFailure('Failed to add track to playlist', cause: e),
      );
    } finally {
      completion.complete();
      if (identical(_pendingAdditions[playlistId], completion.future)) {
        unawaited(_pendingAdditions.remove(playlistId));
      }
    }
  }

  Future<void> _appendTracks(String playlistId, List<String> trackIds) =>
      _database.transaction(() async {
        final entries = _database.playlistTracks;
        final placeholders = _database.playlistUnavailableEntries;
        final highestTrack = entries.sortOrder.max();
        final highestUnavailable = placeholders.sortOrder.max();
        final lastTrack =
            await (_database.selectOnly(entries)
                  ..addColumns([highestTrack])
                  ..where(entries.playlistId.equals(playlistId)))
                .getSingle();
        final lastUnavailable =
            await (_database.selectOnly(placeholders)
                  ..addColumns([highestUnavailable])
                  ..where(placeholders.playlistId.equals(playlistId)))
                .getSingle();
        final trackOrder = lastTrack.read(highestTrack) ?? -1;
        final unavailableOrder = lastUnavailable.read(highestUnavailable) ?? -1;
        final start =
            (trackOrder > unavailableOrder ? trackOrder : unavailableOrder) + 1;
        for (final (index, trackId) in trackIds.indexed) {
          await _appendTrack(playlistId, trackId, start + index);
        }
      });

  Future<String> _requireCookie() async {
    if (_youtubeMusicCookie case final load?) return load();
    throw const AuthenticationFailure(
      'Sign in to YouTube Music to sync playlists.',
    );
  }

  Future<String> _requireVideoId(String trackId) async {
    final track = await (_database.select(
      _database.tracks,
    )..where((row) => row.id.equals(trackId))).getSingleOrNull();
    if (track?.youtubeVideoId case final videoId?) return videoId;
    throw const ValidationFailure(
      'Synced playlists accept YouTube Music songs.',
    );
  }

  Future<void> _appendTrack(
    String playlistId,
    String trackId,
    int order,
  ) async {
    final tracks = _database.tracks;
    final track =
        await (_database.selectOnly(tracks)
              ..addColumns([tracks.id])
              ..where(tracks.id.equals(trackId)))
            .getSingleOrNull();
    if (track == null) {
      throw StateError('The track is no longer in the library.');
    }

    final now = DateTime.now();
    await _database
        .into(_database.playlistTracks)
        .insert(
          PlaylistTracksCompanion(
            id: Value('plt_${now.microsecondsSinceEpoch}'),
            playlistId: Value(playlistId),
            trackId: Value(trackId),
            sortOrder: Value(order),
            addedAt: Value(now),
          ),
        );
    final entries = _database.playlistTracks;
    final count = entries.id.count();
    final membership =
        await (_database.selectOnly(entries)
              ..addColumns([count])
              ..where(entries.playlistId.equals(playlistId)))
            .getSingle();
    final updated =
        await (_database.update(
          _database.playlists,
        )..where((tbl) => tbl.id.equals(playlistId))).write(
          PlaylistsCompanion(
            trackCount: Value(membership.read(count) ?? 0),
            updatedAt: Value(now),
          ),
        );
    if (updated != 1) {
      throw StateError('The playlist is no longer in the library.');
    }
  }

  @override
  Future<Result<void, AppFailure>> removeTrackFromPlaylist(
    String playlistId,
    String trackId,
  ) => _removePlaylistRows(playlistId, trackId, byEntry: false);

  @override
  Future<Result<void, AppFailure>> removePlaylistEntry(
    String playlistId,
    String entryId,
  ) => _removePlaylistRows(playlistId, entryId, byEntry: true);

  Future<Result<void, AppFailure>> _removePlaylistRows(
    String playlistId,
    String id, {
    required bool byEntry,
  }) async {
    try {
      await _database.transaction(() async {
        await (_database.delete(_database.playlistTracks)..where(
              (tbl) =>
                  tbl.playlistId.equals(playlistId) &
                  (byEntry ? tbl.id : tbl.trackId).equals(id),
            ))
            .go();

        final remaining = await _database.compactPlaylistTrackOrder(playlistId);

        await (_database.update(
          _database.playlists,
        )..where((tbl) => tbl.id.equals(playlistId))).write(
          PlaylistsCompanion(
            trackCount: Value(remaining),
            updatedAt: Value(DateTime.now()),
          ),
        );
      });
      return const Result.success(null);
    } catch (e) {
      return Result.failure(
        DatabaseFailure('Failed to remove track from playlist', cause: e),
      );
    }
  }

  @override
  Future<Result<void, AppFailure>> reorderPlaylistTracks(
    String playlistId,
    int oldIndex,
    int newIndex,
  ) async {
    try {
      await _database.transaction(() async {
        final items =
            await (_database.select(_database.playlistTracks)
                  ..where((tbl) => tbl.playlistId.equals(playlistId))
                  ..orderBy([(tbl) => OrderingTerm.asc(tbl.sortOrder)]))
                .get();

        if (oldIndex < 0 ||
            oldIndex >= items.length ||
            newIndex < 0 ||
            newIndex >= items.length) {
          return;
        }

        final mutableList = List<PlaylistTrack>.from(items);
        final item = mutableList.removeAt(oldIndex);
        mutableList.insert(newIndex, item);

        for (int i = 0; i < mutableList.length; i++) {
          await (_database.update(
            _database.playlistTracks,
          )..where((tbl) => tbl.id.equals(mutableList[i].id))).write(
            PlaylistTracksCompanion(sortOrder: Value(items[i].sortOrder)),
          );
        }

        await (_database.update(_database.playlists)
              ..where((tbl) => tbl.id.equals(playlistId)))
            .write(PlaylistsCompanion(updatedAt: Value(DateTime.now())));
      });
      return const Result.success(null);
    } catch (e) {
      return Result.failure(
        DatabaseFailure('Failed to reorder playlist', cause: e),
      );
    }
  }
}
