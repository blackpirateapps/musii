import 'package:drift/drift.dart';

import '../../../../core/database/app_database.dart';
import '../../../../core/database/tables.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/result/result.dart';
import '../../domain/album_favorite.dart';

class AlbumFavoriteRepository {
  const AlbumFavoriteRepository(this._database);

  final AppDatabase _database;

  Expression<bool> _matches(AlbumFavorites table, AlbumIdentity identity) =>
      table.source.equals(identity.source.name) &
      table.albumId.equals(identity.id);

  Stream<bool> watchIsFavorite(AlbumIdentity identity) =>
      (_database.select(_database.albumFavorites)
            ..where((table) => _matches(table, identity)))
          .watchSingleOrNull()
          .map((row) => row != null)
          .distinct();

  Future<Result<void, AppFailure>> setFavorite(
    AlbumFavorite album,
    bool favorite,
  ) async {
    try {
      if (favorite) {
        await _database
            .into(_database.albumFavorites)
            .insert(
              AlbumFavoritesCompanion.insert(
                source: album.identity.source.name,
                albumId: album.identity.id,
                browseId: album.browseId,
                title: album.title,
                artist: Value(album.artist),
                year: Value(album.year),
                artworkPath: Value(album.artworkPath),
                artworkUrl: Value(album.artworkUrl),
                addedAt: DateTime.now(),
              ),
              mode: InsertMode.insertOrIgnore,
            );
      } else {
        await (_database.delete(
          _database.albumFavorites,
        )..where((table) => _matches(table, album.identity))).go();
      }
      return const Result.success(null);
    } catch (error) {
      return Result.failure(
        DatabaseFailure('Could not update album favourites.', cause: error),
      );
    }
  }
}
