import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart';
import '../../../core/error/failures.dart';
import '../../../core/result/result.dart';
import '../../library/domain/entities/music_entities.dart';
import '../../metadata/domain/services/metadata_normalization_service.dart';
import '../domain/youtube_music_account.dart';
import '../domain/youtube_music_collection.dart';
import '../domain/youtube_music_explore.dart';
import '../domain/youtube_music_link.dart';
import 'youtube_music_account_repository.dart';
import 'youtube_music_album_lookup.dart';
import 'youtube_music_client.dart';

typedef YouTubeMusicSection = ({
  String title,
  List<Track> tracks,
  List<YouTubeMusicCollection> collections,
});
typedef YouTubeMusicDiscoveryPage = ({
  List<
    ({YouTubeMusicSection section, Map<String, int> ranks, String? nextPage})
  >
  shelves,
  String? nextPage,
});
typedef YouTubeMusicSearchPage = ({List<Track> tracks, String? nextPage});
typedef YouTubeMusicBrowsePage = ({
  List<YouTubeMusicSection> sections,
  String? nextPage,
});
typedef YouTubeMusicAlbumPage = ({
  List<Track> tracks,
  String? nextPage,
  YouTubeAlbumHeader? header,
});

class YouTubeMusicRepository {
  const YouTubeMusicRepository(this._database, this._client, this._accounts);

  final AppDatabase _database;
  final YouTubeMusicClient _client;
  final YouTubeMusicAccountRepository _accounts;

  Future<YouTubeExplorePage<Track>> browseExplore(
    YouTubeExploreFeed feed,
    String region, {
    String? params,
    YouTubeMusicAccount? account,
  }) async {
    final page = await _client.getExplore(
      feed,
      region,
      params: params,
      cookie: account == null ? null : _accounts.cookieFor(account),
    );
    return (
      regions: page.regions,
      sections: [
        for (final section in page.sections)
          (
            title: section.title,
            browseId: section.browseId,
            tracks: [for (final track in section.tracks) _toTrack(track, null)],
            collections: section.collections,
            moods: section.moods,
            ranks: section.ranks,
          ),
      ],
    );
  }

  Future<YouTubeMusicDiscoveryPage> browseHome(
    YouTubeDiscoveryFeed feed,
    String region, {
    String? nextPage,
  }) async {
    final page = await _client.getHome(feed, region, nextPage: nextPage);
    // Public shelves only need the supplied metadata. Playback can enrich
    // missing album credits for the song the listener actually selects.
    return (
      shelves: [
        for (final shelf in page.shelves)
          (
            section: (
              title: shelf.shelf.title,
              tracks: [
                for (final song in shelf.shelf.tracks) _toTrack(song, null),
              ],
              collections: shelf.shelf.collections,
            ),
            ranks: shelf.ranks,
            nextPage: shelf.nextPage,
          ),
      ],
      nextPage: page.nextPage,
    );
  }

  Future<YouTubeMusicBrowsePage> browseCollection(
    String browseId, {
    String? nextPage,
    YouTubeMusicAccount? account,
    String? albumTitle,
  }) async => _toPage(
    await _client.getCollection(
      browseId,
      cookie: account == null ? null : _accounts.cookieFor(account),
      nextPage: nextPage,
    ),
    albumTitle: albumTitle,
  );

  Future<YouTubeMusicAlbumPage> browseAlbum(
    YouTubeMusicCollection album, {
    String? nextPage,
    YouTubeMusicAccount? account,
  }) async {
    final result = await _client.getAlbum(
      album.browseId,
      cookie: account == null ? null : _accounts.cookieFor(account),
      nextPage: nextPage,
    );
    final sections = await _toSections(
      result.page.sections,
      albumTitle: result.header?.title ?? album.title,
    );
    final artworkUrl = result.header?.artworkUrl ?? album.artworkUrl;
    return (
      tracks: [
        for (final section in sections)
          for (final track in section.tracks)
            if (track.artworkUrl == null && artworkUrl != null)
              track.copyWith(artworkUrl: artworkUrl)
            else
              track,
      ],
      nextPage: result.page.nextPage,
      header: result.header,
    );
  }

  Stream<List<SavedYouTubeMusicCollection>> watchSavedCollections(
    YouTubeMusicCategory category,
  ) =>
      (_database.select(_database.youTubeLibraryCollections)
            ..where((table) => table.category.equals(category.name))
            ..orderBy([
              (table) => OrderingTerm.desc(table.addedAt),
              (table) => OrderingTerm.asc(table.browseId),
            ]))
          .watch()
          .map(
            (rows) => [
              for (final row in rows)
                (
                  collection: (
                    category: category,
                    browseId: row.browseId,
                    title: row.title,
                    subtitle: row.subtitle,
                    artworkUrl: row.artworkUrl,
                  ),
                  albumPlaylistId: row.albumPlaylistId,
                ),
            ],
          );

  Future<void> setCollectionSaved(
    YouTubeMusicCollection collection, {
    required bool saved,
    String? albumPlaylistId,
    YouTubeMusicAccount? syncAccount,
  }) async {
    if (collection.category == YouTubeMusicCategory.songs) {
      throw const ValidationFailure('Select an album, playlist, or artist.');
    }
    if (syncAccount != null) {
      await _client.setCollectionInLibrary(
        collection,
        saved: saved,
        albumPlaylistId: albumPlaylistId,
        cookie: _accounts.cookieFor(syncAccount),
      );
    }

    final table = _database.youTubeLibraryCollections;
    try {
      await _database.transaction(() async {
        final browseId = collection.browseId;
        final matches = _database.delete(table)
          ..where((row) {
            var identity = row.browseId.equals(browseId);
            if (albumPlaylistId != null) {
              identity |=
                  row.albumPlaylistId.equals(albumPlaylistId) |
                  row.browseId.equals('VL$albumPlaylistId');
            } else if (collection.category == YouTubeMusicCategory.albums &&
                browseId.startsWith('VLOLAK5uy_')) {
              identity |= row.albumPlaylistId.equals(browseId.substring(2));
            }
            return row.category.equals(collection.category.name) & identity;
          });
        await matches.go();
        if (saved) {
          await _database
              .into(table)
              .insert(
                YouTubeLibraryCollectionsCompanion.insert(
                  category: collection.category.name,
                  browseId: browseId,
                  albumPlaylistId: Value(albumPlaylistId),
                  title: collection.title,
                  subtitle: Value(collection.subtitle),
                  artworkUrl: Value(collection.artworkUrl),
                  addedAt: DateTime.now(),
                ),
              );
        }
      });
    } catch (error) {
      throw DatabaseFailure(
        'Could not update your Musii library.',
        cause: error,
      );
    }
  }

  Future<YouTubeMusicBrowsePage> browseLibrary(
    YouTubeMusicAccount account,
    YouTubeMusicCategory category, {
    String? nextPage,
  }) async => _toPage(
    await _client.getLibrary(
      category,
      _accounts.cookieFor(account),
      nextPage: nextPage,
    ),
  );

  Future<YouTubeMusicBrowsePage> browseMixes(
    YouTubeMusicAccount account, {
    String? nextPage,
  }) async => _toPage(
    await _client.getMixes(_accounts.cookieFor(account), nextPage: nextPage),
  );

  Future<YouTubeMusicBrowsePage> browseCommunityPlaylists(
    YouTubeMusicAccount account,
    String region, {
    String? nextPage,
  }) async {
    final page = await _client.getCommunityPlaylists(
      _accounts.cookieFor(account),
      region,
      nextPage: nextPage,
    );
    return (
      sections: [
        for (final section in page.sections)
          (
            title: section.title,
            tracks: const <Track>[],
            collections: youtubeMusicPlaylists(section.collections),
          ),
      ],
      nextPage: page.nextPage,
    );
  }

  Future<YouTubeMusicBrowsePage> _toPage(
    YouTubeBrowsePage page, {
    String? albumTitle,
  }) async => (
    sections: await _toSections(page.sections, albumTitle: albumTitle),
    nextPage: page.nextPage,
  );

  Future<YouTubeCollectionSearchPage> searchCollections(
    String query,
    YouTubeMusicCategory category, {
    String? nextPage,
  }) => _client.searchCollections(query, category, nextPage: nextPage);

  Future<YouTubeMusicSearchPage> searchSongs(
    String query, {
    String? nextPage,
    bool resolveAlbumNames = true,
    bool importEligibleOnly = false,
  }) async {
    final page = await _client.searchSongs(
      query,
      nextPage: nextPage,
      importEligibleOnly: importEligibleOnly,
    );
    final albums = resolveAlbumNames
        ? await _resolveAlbums(page.tracks)
        : const <String, String>{};
    return (
      tracks: [
        for (final song in page.tracks) _toTrack(song, albums[song.videoId]),
      ],
      nextPage: page.nextPage,
    );
  }

  Future<Result<Track, AppFailure>> importLink(String link) async {
    final videoId = youtubeVideoIdFromLink(link);
    if (videoId == null) {
      return const Result.failure(
        ValidationFailure('Paste a YouTube Music or YouTube song link.'),
      );
    }

    try {
      final track = await loadSong(videoId);
      await saveTracks([track]);
      return Result.success(track);
    } on AppFailure catch (failure) {
      return Result.failure(failure);
    }
  }

  Future<Track> loadSong(String videoId) async {
    if (!isYouTubeVideoId(videoId)) {
      throw const ValidationFailure('This song link is invalid.');
    }
    final details = await _client.getTrack(videoId);
    final albums = await _resolveAlbums([details]);
    return _toTrack(details, albums[videoId]);
  }

  Future<int> resolveTrackDurationMs(String videoId) async =>
      (await _client.getTrack(videoId)).durationMs;

  Future<Map<String, int>> resolveTrackDurationsMs(Set<String> videoIds) async {
    if (videoIds.isEmpty) return {};
    final tracks = _database.tracks;
    final saved =
        await (_database.selectOnly(tracks)
              ..addColumns([tracks.youtubeVideoId, tracks.durationMs])
              ..where(tracks.youtubeVideoId.isIn(videoIds)))
            .get();
    final durations = <String, int>{
      for (final row in saved)
        if (row.read(tracks.durationMs) case final duration?
            when duration > 0 && duration <= 7200000)
          row.read(tracks.youtubeVideoId)!: duration,
    };
    final missing = videoIds.difference(durations.keys.toSet()).toList();
    if (missing.isNotEmpty) {
      try {
        durations.addAll(await _client.getTrackDurations(missing));
      } on AppFailure {
        // A missing catalog response can still be resolved song by song.
      }
    }
    return durations;
  }

  Future<({String? artworkPath, String? artworkUrl, String? albumName})?>
  savedTrackArtwork(String trackId) async {
    final row = await (_database.select(
      _database.tracks,
    )..where((track) => track.id.equals(trackId))).getSingleOrNull();
    if (row == null) return null;
    return (
      artworkPath: row.artworkPath,
      artworkUrl: row.artworkUrl,
      albumName: row.albumName,
    );
  }

  Future<void> saveTracks(
    List<Track> tracks, {
    bool preserveExisting = false,
  }) async {
    final now = DateTime.now();
    try {
      await _database.batch((batch) {
        for (final track in tracks) {
          final artist = track.artistName == null
              ? const Value<String?>.absent()
              : Value(track.artistName);
          final duration = track.durationMs == 0
              ? const Value<int>.absent()
              : Value(track.durationMs);
          final album = track.albumName == null
              ? const Value<String?>.absent()
              : Value(track.albumName);
          final artwork = track.artworkUrl == null
              ? const Value<String?>.absent()
              : Value(track.artworkUrl);
          batch.insert(
            _database.tracks,
            TracksCompanion.insert(
              id: track.id,
              sourceId: track.sourceId,
              youtubeVideoId: Value(track.youtubeVideoId),
              title: track.title,
              normalizedTitle: track.normalizedTitle,
              artistName: artist,
              albumName: album,
              durationMs: duration,
              artworkUrl: artwork,
              createdAt: now,
              updatedAt: now,
            ),
            mode: preserveExisting
                ? InsertMode.insertOrIgnore
                : InsertMode.insert,
            onConflict: preserveExisting
                ? null
                : DoUpdate(
                    (_) => TracksCompanion(
                      title: Value(track.title),
                      normalizedTitle: Value(track.normalizedTitle),
                      artistName: artist,
                      albumName: album,
                      durationMs: duration,
                      artworkUrl: artwork,
                      updatedAt: Value(now),
                    ),
                  ),
          );
        }
      });
    } catch (error) {
      throw DatabaseFailure('Could not save the YouTube tracks.', cause: error);
    }
  }

  Track _toTrack(YouTubeTrackInfo details, String? albumFallback) => Track(
    id: 'youtube_${details.videoId}',
    sourceId: 'source_youtube_music',
    youtubeVideoId: details.videoId,
    title: details.title,
    normalizedTitle: MetadataNormalizationService.searchKey(details.title),
    artistName: details.artist,
    albumName: details.albumName ?? albumFallback,
    durationMs: details.durationMs,
    explicit: details.explicit,
    artworkUrl: details.artworkUrl,
  );

  Future<Map<String, String>> _resolveAlbums(
    Iterable<YouTubeTrackInfo> songs, {
    String? albumTitle,
  }) async {
    final known = {
      for (final song in songs) song.videoId: ?(song.albumName ?? albumTitle),
    };
    await rememberYouTubeAlbums(_database, known);
    if (albumTitle != null) return known;
    final missing = songs
        .map((song) => song.videoId)
        .where((id) => !known.containsKey(id));
    return {
      ...known,
      ...await resolveYouTubeAlbums(_database, _client, missing),
    };
  }

  Future<List<YouTubeMusicSection>> _toSections(
    List<YouTubeHomeShelf> shelves, {
    String? albumTitle,
  }) async {
    final albums = await _resolveAlbums(
      shelves.expand((shelf) => shelf.tracks),
      albumTitle: albumTitle,
    );
    return [
      for (final shelf in shelves)
        (
          title: shelf.title,
          tracks: [
            for (final song in shelf.tracks)
              _toTrack(song, albums[song.videoId]),
          ],
          collections: shelf.collections,
        ),
    ];
  }
}
