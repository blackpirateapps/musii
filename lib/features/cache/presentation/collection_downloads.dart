import 'dart:convert';

import 'package:drift/drift.dart' show OrderingTerm, TableUpdateQuery, Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/bootstrap/providers.dart';
import '../../../core/database/app_database.dart';
import '../../../core/error/failures.dart';
import '../../favorites/domain/album_favorite.dart';
import '../../library/domain/entities/music_entities.dart';
import 'local_audio_availability.dart';

class DownloadCollection {
  const DownloadCollection({
    required this.id,
    required this.title,
    this.album,
    this.artworkPath,
    this.artworkUrl,
  });

  factory DownloadCollection.album(AlbumFavorite album) => DownloadCollection(
    id: 'album:${album.identity.source.name}:${album.identity.id}',
    title: album.title,
    album: album,
    artworkPath: album.artworkPath,
    artworkUrl: album.artworkUrl,
  );

  final String id;
  final String title;
  final AlbumFavorite? album;
  final String? artworkPath;
  final String? artworkUrl;
}

typedef DownloadedCollection = ({
  DownloadCollection collection,
  List<String> trackIds,
});

final downloadedCollectionsProvider =
    FutureProvider.autoDispose<List<DownloadedCollection>>((ref) async {
      final db = ref.watch(appDatabaseProvider);
      final table = db.downloadedCollections;
      final changes = db
          .tableUpdates(TableUpdateQuery.onTable(table))
          .listen((_) => ref.invalidateSelf());
      ref.onDispose(changes.cancel);
      final rows = await (db.select(
        table,
      )..orderBy([(row) => OrderingTerm.asc(row.title)])).get();
      return rows.map(_restoreCollection).toList();
    }, retry: (_, _) => null);

DownloadedCollection _restoreCollection(DownloadedCollectionRow row) {
  final source = AlbumSource.values
      .where((source) => source.name == row.albumSource)
      .firstOrNull;
  final AlbumFavorite? album =
      row.isAlbum &&
          source != null &&
          row.albumId != null &&
          row.albumBrowseId != null
      ? (
          identity: (source: source, id: row.albumId!),
          browseId: row.albumBrowseId!,
          title: row.title,
          artist: row.artist,
          year: row.year,
          artworkPath: row.artworkPath,
          artworkUrl: row.artworkUrl,
        )
      : null;
  return (
    collection: DownloadCollection(
      id: row.id,
      title: row.title,
      album: album,
      artworkPath: row.artworkPath,
      artworkUrl: row.artworkUrl,
    ),
    trackIds: (jsonDecode(row.trackIdsJson) as List).cast<String>(),
  );
}

final isCollectionDownloadedProvider = Provider.autoDispose
    .family<bool, String>((ref, id) {
      final trackIds = ref.watch(
        downloadedCollectionsProvider.select(
          (collections) => collections.value
              ?.where((record) => record.collection.id == id)
              .firstOrNull
              ?.trackIds,
        ),
      );
      if (trackIds == null || trackIds.isEmpty) return false;
      return ref.watch(
        localAudioAvailabilityProvider.select(
          (availability) => trackIds.every(
            (id) =>
                availability.value?[id] == LocalAudioAvailability.downloaded,
          ),
        ),
      );
    });

typedef CollectionDownloadProgress = ({int attempted, int? total});

final collectionDownloadsProvider =
    NotifierProvider<
      CollectionDownloads,
      Map<String, CollectionDownloadProgress>
    >(CollectionDownloads.new);

class CollectionDownloads
    extends Notifier<Map<String, CollectionDownloadProgress>> {
  @override
  Map<String, CollectionDownloadProgress> build() => const {};

  Future<({int failed, int total})?> download(
    DownloadCollection collection,
    Future<List<Track>> Function() loadTracks,
  ) async {
    final id = collection.id;
    if (state.containsKey(id)) return null;
    state = {...state, id: (attempted: 0, total: null)};

    try {
      final db = ref.read(appDatabaseProvider);
      final cache = ref.read(cacheRepositoryProvider);
      final catalog = ref.read(youtubeMusicRepositoryProvider);
      final tracks = await loadTracks();
      if (tracks.isEmpty) {
        throw const CacheFailure('There are no songs to download.');
      }

      final remote = tracks.where((track) => track.youtubeVideoId != null);
      if (remote.isNotEmpty) {
        await catalog.saveTracks(remote.toList(), preserveExisting: true);
      }
      final album = collection.album;
      await db
          .into(db.downloadedCollections)
          .insertOnConflictUpdate(
            DownloadedCollectionsCompanion.insert(
              id: id,
              title: collection.title,
              isAlbum: album != null,
              albumSource: Value(album?.identity.source.name),
              albumId: Value(album?.identity.id),
              albumBrowseId: Value(album?.browseId),
              artist: Value(album?.artist),
              year: Value(album?.year),
              artworkPath: Value(collection.artworkPath),
              artworkUrl: Value(collection.artworkUrl),
              trackIdsJson: jsonEncode(
                tracks.map((track) => track.id).toList(),
              ),
            ),
          );

      final trackIds = tracks.map((track) => track.id).toSet();
      var attempted = 0;
      var failed = 0;
      for (final trackId in trackIds) {
        if (!ref.mounted) return null;
        state = {...state, id: (attempted: attempted, total: trackIds.length)};
        final result = await cache.pinTrackOffline(trackId);
        if (result.isFailure) failed++;
        attempted++;
      }
      return (failed: failed, total: trackIds.length);
    } finally {
      if (ref.mounted) state = {...state}..remove(id);
    }
  }
}
