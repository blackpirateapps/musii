import 'dart:io';
import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'tables.dart';
import '../../features/metadata/domain/services/metadata_normalization_service.dart';

part 'app_database.g.dart';

extension TrackAudioVersion on TrackRow {
  String get driveAudioVersion => jsonEncode([
    driveFileId,
    driveMd5Checksum,
    driveModifiedAt?.millisecondsSinceEpoch,
    fileSize,
  ]);
}

@DriftDatabase(
  tables: [
    Users,
    MusicSources,
    DriveFolders,
    Artists,
    Albums,
    Genres,
    Tracks,
    TrackSources,
    Playlists,
    PlaylistTracks,
    Favorites,
    AlbumFavorites,
    YouTubeLibraryCollections,
    RecentlyPlayed,
    PlaybackQueue,
    CacheEntries,
    DownloadedCollections,
    SyncRuns,
    DiscoveredFiles,
    SyncErrors,
    Artworks,
    AppSettings,
    PlaybackStates,
    Lyrics,
    OnlineLyrics,
    LyricLines,
    LyricWords,
    LastFmAccounts,
    PendingScrobbles,
    ScrobbleHistory,
    PendingListenBrainzListens,
    PlaylistImportJobs,
    PlaylistImportEntries,
    PlaylistUnavailableEntries,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? e]) : super(e ?? _openConnection());

  @override
  int get schemaVersion => 20;

  @override
  MigrationStrategy get migration {
    return MigrationStrategy(
      onCreate: (Migrator m) async {
        await m.createAll();
        await customStatement(
          'CREATE INDEX IF NOT EXISTS idx_playlist_import_source '
          'ON playlist_import_jobs(source_key, updated_at);',
        );
        // Create indexes for fast search and relations
        await customStatement(
          'CREATE INDEX IF NOT EXISTS idx_tracks_search ON tracks(normalized_title, artist_name, album_name);',
        );
        await customStatement(
          'CREATE INDEX IF NOT EXISTS idx_tracks_album ON tracks(album_id);',
        );
        await customStatement(
          'CREATE INDEX IF NOT EXISTS idx_tracks_artist ON tracks(artist_id);',
        );
        await customStatement(
          'CREATE INDEX IF NOT EXISTS idx_tracks_drive ON tracks(drive_file_id);',
        );
        await customStatement(
          'CREATE INDEX IF NOT EXISTS idx_albums_artist ON albums(artist_id);',
        );
        await customStatement(
          'CREATE INDEX IF NOT EXISTS idx_lyrics_track ON lyrics(track_id);',
        );
        await customStatement(
          'CREATE INDEX IF NOT EXISTS idx_lyric_lines_lyrics ON lyric_lines(lyrics_id, sequence);',
        );
        await customStatement(
          'CREATE INDEX IF NOT EXISTS idx_lyric_words_line ON lyric_words(line_id, word_index);',
        );
        await customStatement(
          'CREATE INDEX IF NOT EXISTS idx_sync_runs_status ON sync_runs(status, started_at);',
        );
        await customStatement(
          'CREATE INDEX IF NOT EXISTS idx_discovered_files_sync ON discovered_files(sync_run_id);',
        );
        await customStatement(
          'CREATE INDEX IF NOT EXISTS idx_pending_scrobbles_status ON pending_scrobbles(status, timestamp);',
        );
        await customStatement(
          'CREATE INDEX IF NOT EXISTS idx_scrobble_history_time ON scrobble_history(scrobbled_at);',
        );
      },
      onUpgrade: (Migrator m, int from, int to) async {
        if (from < 2) {
          await _createTableSafely(m, lyrics);
          await _createTableSafely(m, lyricLines);
          await customStatement(
            'CREATE INDEX IF NOT EXISTS idx_lyrics_track ON lyrics(track_id);',
          );
          await customStatement(
            'CREATE INDEX IF NOT EXISTS idx_lyric_lines_lyrics ON lyric_lines(lyrics_id, sequence);',
          );
        }
        if (from < 3) {
          await _createTableSafely(m, lyricWords);
          await customStatement(
            'CREATE INDEX IF NOT EXISTS idx_lyric_words_line ON lyric_words(line_id, word_index);',
          );
        }
        if (from < 4) {
          await _addColumnSafely(m, syncRuns, syncRuns.rootFolderId);
          await _addColumnSafely(m, syncRuns, syncRuns.rootFolderName);
          await _addColumnSafely(m, syncRuns, syncRuns.updatedAt);
          await _addColumnSafely(m, syncRuns, syncRuns.lastCheckpointAt);
          await _addColumnSafely(m, syncRuns, syncRuns.phase);
          await _addColumnSafely(m, syncRuns, syncRuns.currentFile);
          await _addColumnSafely(m, syncRuns, syncRuns.errorMessage);
          await _addColumnSafely(m, syncRuns, syncRuns.progressPercent);
          await customStatement(
            'CREATE INDEX IF NOT EXISTS idx_sync_runs_status ON sync_runs(status, started_at);',
          );
        }
        if (from < 5) {
          await _createTableSafely(m, discoveredFiles);
          await _addColumnSafely(m, syncRuns, syncRuns.discoveryCompleted);
          await _addColumnSafely(m, syncRuns, syncRuns.pendingFoldersJson);
          await _addColumnSafely(m, syncRuns, syncRuns.visitedFoldersJson);
          await customStatement(
            'CREATE INDEX IF NOT EXISTS idx_discovered_files_sync ON discovered_files(sync_run_id);',
          );
        }
        if (from < 7) {
          await _addColumnSafely(m, albums, albums.driveArtworkFingerprint);
          await _addColumnSafely(m, tracks, tracks.artworkPath);
          await _addColumnSafely(m, tracks, tracks.embeddedArtworkPath);
          await _addColumnSafely(m, tracks, tracks.sidecarFingerprint);
        }
        if (from < 6) {
          if (!await _columnExists('albums', 'album_key')) {
            await m.alterTable(
              TableMigration(
                albums,
                columnTransformer: {albums.albumKey: albums.id},
              ),
            );
          }
          await reconcileDuplicateAlbums();
        }
        if (from < 7) {
          await reconcileDuplicateAlbums();
        }
        if (from < 8) {
          await _createTableSafely(m, lastFmAccounts);
          await _createTableSafely(m, pendingScrobbles);
          await _createTableSafely(m, scrobbleHistory);
          await customStatement(
            'CREATE INDEX IF NOT EXISTS idx_pending_scrobbles_status ON pending_scrobbles(status, timestamp);',
          );
          await customStatement(
            'CREATE INDEX IF NOT EXISTS idx_scrobble_history_time ON scrobble_history(scrobbled_at);',
          );
        }
        if (from < 9) {
          await _addColumnSafely(
            m,
            discoveredFiles,
            discoveredFiles.isProcessed,
          );
          await _addColumnSafely(
            m,
            discoveredFiles,
            discoveredFiles.processStatus,
          );
          await _addColumnSafely(
            m,
            discoveredFiles,
            discoveredFiles.processedAt,
          );
        }
        if (from < 10) {
          await _addColumnSafely(m, tracks, tracks.artworkPath);
          await customStatement('''
            UPDATE tracks 
            SET artwork_path = (
              SELECT albums.artwork_path 
              FROM albums 
              WHERE albums.id = tracks.album_id
            )
            WHERE tracks.album_id IS NOT NULL;
          ''');
        }
        if (from < 11) {
          await _addColumnSafely(m, syncRuns, syncRuns.forceSync);
          await _addColumnSafely(m, tracks, tracks.embeddedArtworkPath);
          await _addColumnSafely(m, tracks, tracks.sidecarFingerprint);
          await _addColumnSafely(m, albums, albums.driveArtworkFingerprint);
          // The old 'primary' placeholder cannot establish account ownership.
          const knownOwner = """
            SELECT users.id FROM users JOIN music_sources
              ON users.email = music_sources.account_email
            WHERE music_sources.id = 'source_gdrive'
          """;
          await customStatement("""
            UPDATE tracks SET source_id = 'source_gdrive_' || ($knownOwner)
            WHERE source_id = 'source_gdrive' AND (SELECT COUNT(*) FROM ($knownOwner)) = 1
          """);
          await customStatement("""
            UPDATE sync_runs SET source_id = 'source_gdrive_' || ($knownOwner)
            WHERE source_id = 'source_gdrive' AND (SELECT COUNT(*) FROM ($knownOwner)) = 1
          """);
          await customStatement("""
            UPDATE music_sources SET id = 'source_gdrive_' || ($knownOwner)
            WHERE id = 'source_gdrive' AND (SELECT COUNT(*) FROM ($knownOwner)) = 1
          """);
          // Older discovery snapshots could be incomplete even with a completion marker.
          await customStatement("""
            DELETE FROM discovered_files WHERE sync_run_id IN (
              SELECT id FROM sync_runs WHERE status != 'completed'
            )
          """);
          await customStatement("""
            UPDATE sync_runs
            SET discovery_completed = 0, pending_folders_json = NULL,
                visited_folders_json = NULL, files_discovered = 0,
                files_processed = 0, files_added = 0, files_updated = 0,
                files_removed = 0, errors_count = 0, progress_percent = 0
            WHERE status != 'completed'
          """);
        }
        if (from < 12) {
          await _createTableSafely(m, trackSources);
          await customStatement('''
            INSERT OR IGNORE INTO track_sources (source_id, track_id)
            SELECT source_id, id FROM tracks
          ''');
          await customStatement('''
            INSERT OR IGNORE INTO track_sources (source_id, track_id)
            SELECT run.source_id, track.id
            FROM sync_runs AS run
            JOIN discovered_files AS file ON file.sync_run_id = run.id
            JOIN tracks AS track ON track.drive_file_id = file.drive_file_id
            WHERE run.id = (
              SELECT latest.id FROM sync_runs AS latest
              WHERE latest.source_id = run.source_id AND latest.status = 'completed'
              ORDER BY latest.started_at DESC, latest.id DESC LIMIT 1
            ) AND run.discovery_completed = 1 AND file.is_lrc = 0
          ''');
        }
        if (from < 13 && !await _columnExists('tracks', 'youtube_video_id')) {
          await m.alterTable(
            TableMigration(
              tracks,
              newColumns: [tracks.youtubeVideoId, tracks.artworkUrl],
            ),
          );
        }
        if (from < 14) {
          await _createTableSafely(m, albumFavorites);
        }
        if (from < 15) {
          await _createTableSafely(m, pendingListenBrainzListens);
        }
        if (from < 16) {
          await _createTableSafely(m, onlineLyrics);
        }
        if (from < 17) {
          await _createTableSafely(m, youTubeLibraryCollections);
        }
        if (from < 18) {
          await _createTableSafely(m, downloadedCollections);
        }
        if (from < 19 &&
            !await _columnExists('playlists', 'youtube_playlist_id')) {
          await m.addColumn(playlists, playlists.youtubePlaylistId);
        }
        if (from < 20) {
          await _createTableSafely(m, playlistImportJobs);
          await _createTableSafely(m, playlistImportEntries);
          await _createTableSafely(m, playlistUnavailableEntries);
          await customStatement(
            'CREATE INDEX IF NOT EXISTS idx_playlist_import_source '
            'ON playlist_import_jobs(source_key, updated_at);',
          );
        }
      },
      beforeOpen: (details) async {
        await customStatement('PRAGMA foreign_keys = ON');
      },
    );
  }

  Future<int> compactPlaylistTrackOrder(String playlistId) async {
    final remaining =
        await (select(playlistTracks)
              ..where((row) => row.playlistId.equals(playlistId))
              ..orderBy([(row) => OrderingTerm.asc(row.sortOrder)]))
            .get();
    final unavailable =
        await (select(playlistUnavailableEntries)
              ..where((row) => row.playlistId.equals(playlistId))
              ..limit(1))
            .getSingleOrNull();
    if (unavailable == null) {
      await batch((batch) {
        for (final (index, item) in remaining.indexed) {
          if (item.sortOrder == index) continue;
          batch.update(
            playlistTracks,
            PlaylistTracksCompanion(sortOrder: Value(index)),
            where: (row) => row.id.equals(item.id),
          );
        }
      });
    }
    return remaining.length;
  }

  Future<bool> _tableExists(String tableName) async {
    final result = await customSelect(
      "SELECT count(*) AS cnt FROM sqlite_master WHERE type='table' AND name=?",
      variables: [Variable.withString(tableName)],
    ).getSingle();
    return result.read<int>('cnt') > 0;
  }

  Future<bool> _columnExists(String tableName, String columnName) async {
    final result = await customSelect('PRAGMA table_info("$tableName");').get();
    return result.any((row) => row.read<String>('name') == columnName);
  }

  Future<void> _createTableSafely(Migrator m, TableInfo table) async {
    if (!await _tableExists(table.actualTableName)) {
      await m.createTable(table);
    }
  }

  Future<void> _addColumnSafely(
    Migrator m,
    TableInfo table,
    GeneratedColumn column,
  ) async {
    if (await _tableExists(table.actualTableName)) {
      if (!await _columnExists(table.actualTableName, column.name)) {
        await m.addColumn(table, column);
      }
    }
  }

  Selectable<ArtistRow> selectArtistsWithCounts({
    String? pattern,
    String escape = '!',
  }) => customSelect(
    """
        SELECT artist.id, artist.name, artist.normalized_name, artist.artwork_path,
          (SELECT COUNT(*) FROM tracks WHERE artist_id = artist.id) AS track_count,
          (SELECT COUNT(*) FROM albums WHERE artist_id = artist.id) AS album_count
        FROM artists AS artist
        ${pattern == null ? '' : 'WHERE artist.normalized_name LIKE ? ESCAPE ? OR artist.name LIKE ? ESCAPE ?'}
        ORDER BY artist.normalized_name
        """,
    variables: [
      if (pattern != null) ...[
        Variable.withString(pattern),
        Variable.withString(escape),
        Variable.withString(pattern),
        Variable.withString(escape),
      ],
    ],
    readsFrom: {artists, tracks, albums},
  ).map((row) => artists.map(row.data));

  Future<void> reconcileDuplicateAlbums() async {
    final hasArtworkCol = await _columnExists('tracks', 'artwork_path');
    final allAlbums = await select(albums).get();
    final Map<String, List<AlbumRow>> titleGroups = {};

    for (final album in allAlbums) {
      titleGroups.putIfAbsent(album.normalizedTitle, () => []).add(album);
    }

    for (final entry in titleGroups.entries) {
      final group = entry.value;

      if (group.length == 1) {
        final album = group.first;
        final tracksInAlbum = await (select(
          tracks,
        )..where((t) => t.albumId.equals(album.id))).get();

        if (tracksInAlbum.isEmpty) {
          await (delete(albums)..where((t) => t.id.equals(album.id))).go();
          continue;
        }

        String effectiveArtist = album.artistName ?? 'Unknown Artist';
        for (final track in tracksInAlbum) {
          if (track.albumArtist != null &&
              track.albumArtist!.trim().isNotEmpty) {
            effectiveArtist = track.albumArtist!;
            break;
          }
        }

        final canonicalKey = MetadataNormalizationService.computeAlbumKey(
          albumName: album.title,
          albumArtist: effectiveArtist,
          trackArtist: album.artistName ?? 'Unknown Artist',
        );

        final totalMs = tracksInAlbum.fold<int>(
          0,
          (sum, t) => sum + t.durationMs,
        );
        await (update(albums)..where((t) => t.id.equals(album.id))).write(
          AlbumsCompanion(
            albumKey: Value(canonicalKey),
            artistName: Value(effectiveArtist),
            trackCount: Value(tracksInAlbum.length),
            totalDurationMs: Value(totalMs),
          ),
        );

        final albumArt =
            album.artworkPath != null && album.artworkPath!.isNotEmpty
            ? album.artworkPath
            : null;

        await (update(tracks)..where((t) => t.albumId.equals(album.id))).write(
          TracksCompanion(
            albumArtist: Value(effectiveArtist),
            artworkPath: hasArtworkCol && albumArt != null
                ? Value(albumArt)
                : const Value.absent(),
          ),
        );
        continue;
      }

      // group.length > 1: Multiple albums share the same normalizedTitle
      // Sort so base/shorter artists come first (e.g. "Daft Punk" before "Daft Punk feat. X")
      group.sort((a, b) {
        final aLen = (a.artistName ?? '').length;
        final bLen = (b.artistName ?? '').length;
        return aLen.compareTo(bLen);
      });

      final List<List<AlbumRow>> subGroups = [];

      for (final alb in group) {
        final albTracks = await (select(
          tracks,
        )..where((t) => t.albumId.equals(alb.id))).get();

        String? albAlbumArtist;
        for (final t in albTracks) {
          if (t.albumArtist != null && t.albumArtist!.trim().isNotEmpty) {
            albAlbumArtist = t.albumArtist!.trim();
            break;
          }
        }

        bool placed = false;
        for (final subGroup in subGroups) {
          // Check compatibility against any member in the subGroup
          for (final member in subGroup) {
            final memTracks = await (select(
              tracks,
            )..where((t) => t.albumId.equals(member.id))).get();

            String? memAlbumArtist;
            for (final t in memTracks) {
              if (t.albumArtist != null && t.albumArtist!.trim().isNotEmpty) {
                memAlbumArtist = t.albumArtist!.trim();
                break;
              }
            }

            if (_areAlbumArtistsCompatible(
              alb.artistName,
              member.artistName,
              albAlbumArtist: albAlbumArtist,
              repAlbumArtist: memAlbumArtist,
            )) {
              subGroup.add(alb);
              placed = true;
              break;
            }
          }
          if (placed) break;
        }

        if (!placed) {
          subGroups.add([alb]);
        }
      }

      // Reconcile each sub-group
      for (final subGroup in subGroups) {
        final List<TrackRow> allTracks = [];
        final Map<String, int> albumArtistCounts = {};
        final Map<String, int> trackArtistCounts = {};

        for (final alb in subGroup) {
          final tList = await (select(
            tracks,
          )..where((t) => t.albumId.equals(alb.id))).get();
          allTracks.addAll(tList);
          for (final t in tList) {
            if (t.albumArtist != null && t.albumArtist!.trim().isNotEmpty) {
              final aa = t.albumArtist!.trim();
              albumArtistCounts[aa] = (albumArtistCounts[aa] ?? 0) + 1;
            }
            if (t.artistName != null && t.artistName!.trim().isNotEmpty) {
              final ta = t.artistName!.trim();
              trackArtistCounts[ta] = (trackArtistCounts[ta] ?? 0) + 1;
            }
          }
        }

        if (allTracks.isEmpty) {
          for (final alb in subGroup) {
            await (delete(albums)..where((t) => t.id.equals(alb.id))).go();
          }
          continue;
        }

        // Determine winning canonical artist
        String winningArtist;
        if (albumArtistCounts.isNotEmpty) {
          winningArtist = albumArtistCounts.entries
              .reduce((a, b) => a.value >= b.value ? a : b)
              .key;
        } else {
          winningArtist = _findDominantOrBaseArtist(
            subGroup.map((a) => a.artistName ?? '').toList(),
            trackArtistCounts,
          );
        }

        // Sort to pick survivor: artworkPath != null > trackCount > id
        subGroup.sort((a, b) {
          if ((a.artworkPath != null) != (b.artworkPath != null)) {
            return a.artworkPath != null ? -1 : 1;
          }
          if (a.trackCount != b.trackCount) {
            return b.trackCount.compareTo(a.trackCount);
          }
          return a.id.compareTo(b.id);
        });

        final survivor = subGroup.first;
        final duplicates = subGroup.skip(1).toList();

        final canonicalKey = MetadataNormalizationService.computeAlbumKey(
          albumName: survivor.title,
          albumArtist: winningArtist,
          trackArtist: winningArtist,
        );

        final survivorArt =
            survivor.artworkPath != null && survivor.artworkPath!.isNotEmpty
            ? survivor.artworkPath
            : null;

        if (duplicates.isNotEmpty) {
          final dupIds = duplicates.map((d) => d.id).toList();
          await (update(tracks)..where((t) => t.albumId.isIn(dupIds))).write(
            TracksCompanion(
              albumId: Value(survivor.id),
              albumArtist: Value(winningArtist),
              artworkPath: hasArtworkCol && survivorArt != null
                  ? Value(survivorArt)
                  : const Value.absent(),
            ),
          );
          await (delete(albums)..where((t) => t.id.isIn(dupIds))).go();
        }

        // Also ensure all tracks belonging to survivor inherit artworkPath if missing
        if (hasArtworkCol && survivorArt != null) {
          await (update(tracks)..where(
                (t) => t.albumId.equals(survivor.id) & t.artworkPath.isNull(),
              ))
              .write(TracksCompanion(artworkPath: Value(survivorArt)));
        }

        final survivorTracks = await (select(
          tracks,
        )..where((t) => t.albumId.equals(survivor.id))).get();
        final totalMs = survivorTracks.fold<int>(
          0,
          (sum, t) => sum + t.durationMs,
        );

        await (update(albums)..where((t) => t.id.equals(survivor.id))).write(
          AlbumsCompanion(
            albumKey: Value(canonicalKey),
            artistName: Value(winningArtist),
            trackCount: Value(survivorTracks.length),
            totalDurationMs: Value(totalMs),
          ),
        );

        await (update(
          tracks,
        )..where((t) => t.albumId.equals(survivor.id))).write(
          TracksCompanion(
            albumArtist: Value(winningArtist),
            artworkPath: hasArtworkCol && survivorArt != null
                ? Value(survivorArt)
                : const Value.absent(),
          ),
        );
      }
    }

    // Clean up empty albums & orphan artists
    await customStatement(
      'DELETE FROM albums WHERE id NOT IN (SELECT DISTINCT album_id FROM tracks WHERE album_id IS NOT NULL);',
    );
    await customStatement(
      'DELETE FROM artists WHERE id NOT IN (SELECT DISTINCT artist_id FROM tracks WHERE artist_id IS NOT NULL) AND id NOT IN (SELECT DISTINCT artist_id FROM albums WHERE artist_id IS NOT NULL);',
    );
  }

  bool _areAlbumArtistsCompatible(
    String? a1,
    String? a2, {
    String? albAlbumArtist,
    String? repAlbumArtist,
  }) {
    if (albAlbumArtist != null &&
        repAlbumArtist != null &&
        albAlbumArtist.isNotEmpty &&
        repAlbumArtist.isNotEmpty) {
      return albAlbumArtist.toLowerCase().trim() ==
          repAlbumArtist.toLowerCase().trim();
    }

    final effective1 =
        (albAlbumArtist?.isNotEmpty == true ? albAlbumArtist : a1)
            ?.toLowerCase()
            .trim() ??
        '';
    final effective2 =
        (repAlbumArtist?.isNotEmpty == true ? repAlbumArtist : a2)
            ?.toLowerCase()
            .trim() ??
        '';

    if (effective1.isEmpty || effective2.isEmpty) return true;
    return MetadataNormalizationService.sameArtistCredit(
      effective1,
      effective2,
    );
  }

  String _findDominantOrBaseArtist(
    List<String> albumArtistNames,
    Map<String, int> trackArtistCounts,
  ) {
    if (trackArtistCounts.isNotEmpty) {
      final mostCommon = trackArtistCounts.entries
          .reduce((a, b) => a.value >= b.value ? a : b)
          .key;
      return mostCommon;
    }
    for (final name in albumArtistNames) {
      if (name.trim().isNotEmpty) return name.trim();
    }
    return 'Unknown Artist';
  }
}

LazyDatabase _openConnection() {
  return LazyDatabase(() async {
    final dbFolder = await getApplicationDocumentsDirectory();
    final file = File(p.join(dbFolder.path, 'musii.sqlite'));
    return NativeDatabase.createInBackground(file);
  });
}
