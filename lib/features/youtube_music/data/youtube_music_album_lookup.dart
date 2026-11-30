import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart';
import '../../../core/error/failures.dart';
import '../../../core/logging/app_logger.dart';
import 'youtube_music_client.dart';

Future<Map<String, String>> resolveYouTubeAlbums(
  AppDatabase database,
  YouTubeMusicClient client,
  Iterable<String> videoIds,
) async {
  final ids = videoIds.toSet();
  if (ids.isEmpty) return {};

  final tracks = database.tracks;
  final names = <String, String>{};
  try {
    final knownAlbums =
        await (database.selectOnly(tracks)
              ..addColumns([tracks.youtubeVideoId, tracks.albumName])
              ..where(
                tracks.youtubeVideoId.isIn(ids) & tracks.albumName.isNotNull(),
              ))
            .get();
    for (final row in knownAlbums) {
      final album = row.read(tracks.albumName)?.trim();
      if (album != null && album.isNotEmpty) {
        names[row.read(tracks.youtubeVideoId)!] = album;
      }
    }
  } catch (error) {
    AppLogger.warning(
      LogCategory.metadata,
      'Could not read saved YouTube albums',
      error,
    );
  }

  // A single bounded request keeps album lookup optional for large shelves.
  final missing = ids.where((id) => !names.containsKey(id)).take(50).toList();
  if (missing.isEmpty) return names;

  final Map<String, String> resolved;
  try {
    resolved = await client.getAlbumNames(missing);
  } on AppFailure {
    return names;
  }
  names.addAll(resolved);
  await rememberYouTubeAlbums(database, resolved);
  return names;
}

Future<void> rememberYouTubeAlbums(
  AppDatabase database,
  Map<String, String> albums,
) async {
  if (albums.isEmpty) return;
  try {
    await database.batch((batch) {
      for (final entry in albums.entries) {
        batch.update(
          database.tracks,
          TracksCompanion(albumName: Value(entry.value)),
          where: (row) =>
              row.youtubeVideoId.equals(entry.key) &
              (row.albumName.isNull() | row.albumName.equals('')),
        );
      }
    });
  } catch (error) {
    AppLogger.warning(
      LogCategory.metadata,
      'Could not save YouTube albums',
      error,
    );
  }
}
