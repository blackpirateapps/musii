import 'dart:math' as math;

import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';

import '../../../../core/database/app_database.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/filesystem/app_file_system.dart';
import '../../../../core/result/result.dart';
import '../../../library/domain/entities/music_entities.dart';
import '../../../metadata/domain/services/metadata_normalization_service.dart';
import '../../../playlists/domain/entities/playlist_entities.dart';
import '../../domain/search_relevance.dart';

@immutable
class SearchResults {
  final List<Track> tracks;
  final List<Album> albums;
  final List<Artist> artists;
  final List<Playlist> playlists;

  const SearchResults({
    this.tracks = const [],
    this.albums = const [],
    this.artists = const [],
    this.playlists = const [],
  });

  bool get isEmpty =>
      tracks.isEmpty && albums.isEmpty && artists.isEmpty && playlists.isEmpty;

  bool get isNotEmpty => !isEmpty;
}

abstract class SearchRepository {
  Future<Result<SearchResults, AppFailure>> search(String query);
}

class SearchRepositoryImpl implements SearchRepository {
  final AppDatabase _database;
  final AppFileSystem _fileSystem;

  SearchRepositoryImpl({
    required AppDatabase database,
    AppFileSystem? fileSystem,
  }) : _database = database,
       _fileSystem = fileSystem ?? AppFileSystem.instance;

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
          _resolveArtworkPath(row.albumName, row.albumArtist) ??
          _resolveArtworkPath(row.albumName, row.artistName),
    );
  }

  Future<List<Track>> searchIndexedDriveSongs(
    String query, {
    required String sourceId,
  }) async {
    final relevance = SearchRelevance(query);
    final token = MetadataNormalizationService.searchKey(query)
        .split(' ')
        .where((word) => word.isNotEmpty)
        .firstOrNull;
    if (token == null) return [];
    final tracks = _database.tracks;
    final sources = _database.trackSources;
    final rows =
        await (_database.select(tracks).join([
                innerJoin(sources, sources.trackId.equalsExp(tracks.id)),
              ])
              ..where(
                sources.sourceId.equals(sourceId) &
                    tracks.driveFileId.isNotNull() &
                    (tracks.normalizedTitle.contains(token) |
                        tracks.artistName.lower().contains(token)),
              )
              ..orderBy([
                OrderingTerm.desc(
                  tracks.normalizedTitle.equals(
                    MetadataNormalizationService.searchKey(query),
                  ),
                ),
                OrderingTerm.asc(tracks.id),
              ])
              ..limit(80))
            .get();
    return _rank(
      rows.map((row) => row.readTable(tracks)).toList(),
      title: (row) => row.normalizedTitle,
      score: (row) => math.max(
        relevance.score(row.title),
        relevance.score('${row.title} ${row.artistName ?? ''}'),
      ),
      map: _mapDbTrackToEntity,
    ).take(20).toList();
  }

  @override
  Future<Result<SearchResults, AppFailure>> search(String query) async {
    if (query.trim().isEmpty) return const Result.success(SearchResults());

    try {
      final relevance = SearchRelevance(query);
      final trackRows = await (_database.select(
        _database.tracks,
      )..where((track) => track.driveFileId.isNotNull())).get();
      final albumRows = await _database.select(_database.albums).get();
      final artistRows = await _database.selectArtistsWithCounts().get();
      final playlistRows = await _database.select(_database.playlists).get();

      final artistNames = {
        for (final artist in artistRows) artist.id: artist.name,
      };
      final albumTitles = {
        for (final album in albumRows) album.id: album.title,
      };

      int score(String title, String normalizedTitle, List<String?> credits) {
        final titleScore = math.max(
          relevance.score(title),
          relevance.score(normalizedTitle),
        );
        if (titleScore > 0) return titleScore;
        // Title matches outrank results that only match a credit or genre.
        return credits.map(relevance.score).fold(0, math.max) ~/ 3;
      }

      final tracks = _rank(
        trackRows,
        title: (row) => row.normalizedTitle,
        score: (row) => score(row.title, row.normalizedTitle, [
          row.artistName,
          artistNames[row.artistId],
          row.albumName,
          albumTitles[row.albumId],
          row.albumArtist,
          row.genre,
          row.artistName == null ? null : '${row.title} ${row.artistName}',
        ]),
        map: _mapDbTrackToEntity,
      );
      final albums = _rank(
        albumRows,
        title: (row) => row.normalizedTitle,
        score: (row) => score(row.title, row.normalizedTitle, [
          row.artistName,
          artistNames[row.artistId],
          row.artistName == null ? null : '${row.title} ${row.artistName}',
        ]),
        map: (row) => Album(
          id: row.id,
          title: row.title,
          normalizedTitle: row.normalizedTitle,
          artistId: row.artistId,
          artistName: row.artistName,
          year: row.year,
          artworkPath:
              row.artworkPath ?? _resolveArtworkPath(row.title, row.artistName),
          trackCount: row.trackCount,
          totalDurationMs: row.totalDurationMs,
        ),
      );
      final artists = _rank(
        artistRows,
        title: (row) => row.normalizedName,
        score: (row) => relevance.score(row.name),
        map: (row) => Artist(
          id: row.id,
          name: row.name,
          normalizedName: row.normalizedName,
          artworkPath: row.artworkPath,
          trackCount: row.trackCount,
          albumCount: row.albumCount,
        ),
      );
      final playlists = _rank(
        playlistRows,
        title: (row) => row.name.toLowerCase(),
        score: (row) => relevance.score(row.name),
        map: (row) => Playlist(
          id: row.id,
          name: row.name,
          description: row.description,
          artworkPath: row.artworkPath,
          trackCount: row.trackCount,
          createdAt: row.createdAt,
          updatedAt: row.updatedAt,
        ),
      );

      return Result.success(
        SearchResults(
          tracks: tracks,
          albums: albums,
          artists: artists,
          playlists: playlists,
        ),
      );
    } catch (e) {
      return Result.failure(DatabaseFailure('Search failed', cause: e));
    }
  }

  List<T> _rank<Row, T>(
    List<Row> rows, {
    required String Function(Row) title,
    required int Function(Row) score,
    required T Function(Row) map,
  }) {
    final ranked = <({Row row, int score, int index})>[];
    for (var index = 0; index < rows.length; index++) {
      final row = rows[index];
      final match = score(row);
      if (match > 0) ranked.add((row: row, score: match, index: index));
    }
    ranked.sort((a, b) {
      final byScore = b.score.compareTo(a.score);
      if (byScore != 0) return byScore;
      final byTitle = title(a.row).compareTo(title(b.row));
      return byTitle != 0 ? byTitle : a.index.compareTo(b.index);
    });
    return ranked.map((match) => map(match.row)).toList();
  }
}
