import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:musii/core/database/app_database.dart';
import 'package:musii/features/library/domain/entities/music_entities.dart';
import 'package:musii/features/playlists/domain/entities/playlist.dart';
import 'package:musii/features/search/data/repositories/search_repository_impl.dart';

void main() {
  group('Playlist & Search Entities', () {
    test('Playlist copyWith updates properties accurately', () {
      final now = DateTime.now();
      final playlist = Playlist(
        id: 'pl_1',
        name: 'Chill Vibes',
        description: 'Mellow tunes',
        trackCount: 5,
        createdAt: now,
        updatedAt: now,
      );

      final updated = playlist.copyWith(
        name: 'Super Chill Vibes',
        trackCount: 6,
      );

      expect(updated.id, equals('pl_1'));
      expect(updated.name, equals('Super Chill Vibes'));
      expect(updated.description, equals('Mellow tunes'));
      expect(updated.trackCount, equals(6));
    });

    test(
      'Drive search ranks exact titles and tolerates misspelled names',
      () async {
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);
        final now = DateTime(2026);
        await db
            .into(db.artists)
            .insert(
              ArtistsCompanion.insert(
                id: 'artist',
                name: 'Fleetwood Mac',
                normalizedName: 'fleetwood mac',
              ),
            );
        await db
            .into(db.albums)
            .insert(
              AlbumsCompanion.insert(
                id: 'album',
                albumKey: 'rumours',
                title: 'Rumours',
                normalizedTitle: 'rumours',
                artistId: const Value('artist'),
              ),
            );
        TracksCompanion track(
          String id,
          String title, {
          bool youtube = false,
        }) => TracksCompanion.insert(
          id: id,
          title: title,
          normalizedTitle: title.toLowerCase(),
          sourceId: youtube ? 'youtube' : 'drive',
          driveFileId: youtube ? const Value.absent() : Value(id),
          youtubeVideoId: youtube
              ? const Value('01234567890')
              : const Value.absent(),
          artistId: const Value('artist'),
          albumId: const Value('album'),
          createdAt: now,
          updatedAt: now,
        );
        await db.batch(
          (batch) => batch.insertAll(db.tracks, [
            track('exact', 'Dreams'),
            track('longer', 'Dreams Live'),
            track('remote', 'Dreams', youtube: true),
          ]),
        );
        final repository = SearchRepositoryImpl(database: db);

        final exact = (await repository.search('Dreams')).dataOrNull!;
        expect(exact.tracks.map((track) => track.id), ['exact', 'longer']);
        final transpose = (await repository.search('Dreasm')).dataOrNull!;
        expect(transpose.tracks.map((track) => track.id), ['exact', 'longer']);
        final artist = (await repository.search('Fleewtood Mac')).dataOrNull!;
        expect(artist.artists.single.name, 'Fleetwood Mac');
        expect(artist.albums.single.title, 'Rumours');
        expect(artist.tracks, hasLength(2));
        final album = (await repository.search('Rumors')).dataOrNull!;
        expect(album.albums.single.title, 'Rumours');
        expect(
          (await repository.search('distant')).dataOrNull!.isEmpty,
          isTrue,
        );
      },
    );

    test('SearchResults isEmpty and isNotEmpty behave as expected', () {
      const empty = SearchResults();
      expect(empty.isEmpty, isTrue);
      expect(empty.isNotEmpty, isFalse);

      const track = Track(
        id: 't1',
        driveFileId: 'df1',
        sourceId: 's1',
        title: 'Song A',
        normalizedTitle: 'song a',
      );

      const populated = SearchResults(tracks: [track]);
      expect(populated.isEmpty, isFalse);
      expect(populated.isNotEmpty, isTrue);
      expect(populated.tracks.length, equals(1));
    });
  });
}
