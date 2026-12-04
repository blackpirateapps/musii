import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:musii/app/bootstrap/providers.dart';
import 'package:musii/core/database/app_database.dart';
import 'package:musii/core/filesystem/app_file_system.dart';
import 'package:musii/features/cache/data/repositories/cache_repository_impl.dart';
import 'package:musii/features/favorites/data/repositories/favorite_repository_impl.dart';
import 'package:musii/features/google_drive/data/repositories/google_drive_repository_impl.dart';
import 'package:musii/features/library/data/repositories/music_library_repository_impl.dart';
import 'package:musii/features/library/domain/entities/sync_progress.dart';
import 'package:musii/features/metadata/domain/entities/parsed_audio_metadata.dart';
import 'package:musii/features/playlists/data/repositories/playlist_repository_impl.dart';
import 'package:musii/features/recently_played/data/repositories/recently_played_repository_impl.dart';
import 'package:musii/features/search/data/repositories/search_repository_impl.dart';

import '../../test/integration/google_drive_sync_regression_test.dart'
    show
        AbortAwareClient,
        OfflineArtworkDownloader,
        audio,
        content,
        page,
        unavailable;
import '../../test/integration/library_sync_optimization_and_recovery_test.dart'
    show FakeMetadataExtractor;
import '../../test/unit/google_drive_repository_impl_test.dart'
    show MockAuthRepository;

// Regression coverage for the first music library audit.
void main() {
  late Directory directory;
  late AppDatabase db;
  late SearchRepositoryImpl search;
  late PlaylistRepositoryImpl playlists;
  late FakeMetadataExtractor extractor;
  late MusicLibraryRepositoryImpl library;
  late CacheRepositoryImpl cache;
  late List<Map<String, Object>> listing;
  late Set<String> failingMedia;
  late String mediaBody;
  late List<String> mediaRequests;
  late List<int> listingOffsets;
  final timestamp = DateTime.utc(2026, 11, 26);

  TracksCompanion track(int index, {String? title}) => TracksCompanion.insert(
    id: 't$index',
    driveFileId: Value('file$index'),
    sourceId: 'source_gdrive',
    title: title ?? 'Stress Song $index',
    normalizedTitle: (title ?? 'Stress Song $index').toLowerCase(),
    durationMs: const Value(180000),
    createdAt: timestamp,
    updatedAt: timestamp,
  );

  setUpAll(() async {
    directory = await Directory.systemTemp.createTemp('musii_library_probe_');
    await AppFileSystem.instance.initialize(baseDir: directory);
  });
  tearDownAll(() => directory.delete(recursive: true));

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    search = SearchRepositoryImpl(database: db);
    playlists = PlaylistRepositoryImpl(database: db);
    extractor = FakeMetadataExtractor();
    listing = [];
    failingMedia = {};
    mediaBody = "abc";
    mediaRequests = [];
    listingOffsets = [];
    final drive = GoogleDriveRepositoryImpl(
      authRepository: MockAuthRepository(),
      client: AbortAwareClient((request) async {
        final uri = request.url;
        if (uri.queryParameters['alt'] == 'media') {
          final id = uri.pathSegments.last;
          mediaRequests.add(id);
          return failingMedia.contains(id) ? unavailable() : content(mediaBody);
        }
        final offset = int.parse(uri.queryParameters['pageToken'] ?? '0');
        listingOffsets.add(offset);
        final end = (offset + 100).clamp(0, listing.length);
        return page(
          listing.sublist(offset, end),
          next: end < listing.length ? '$end' : null,
        );
      }),
    );
    cache = CacheRepositoryImpl(database: db, driveRepository: drive);
    library = MusicLibraryRepositoryImpl(
      database: db,
      driveRepository: drive,
      metadataExtractor: extractor,
      artistArtworkDownloader: OfflineArtworkDownloader(db),
    );
  });
  tearDown(() => db.close());

  Future<void> sync() async {
    final result = await library.syncLibrary(
      rootFolderId: 'music',
      rootFolderName: 'Music',
    );
    expect(result.isSuccess, isTrue, reason: result.failureOrNull?.toString());
  }

  test('10,000-track browsing and broad search scale control', () async {
    const size = 10000;
    await db.batch((batch) {
      batch.insertAll(db.tracks, List.generate(size, track));
    });
    final watch = Stopwatch()..start();
    expect(await library.watchAllTracks().first, hasLength(size));
    final browseMs = watch.elapsedMilliseconds;
    watch.reset();
    final broad = (await search.search('stress song')).dataOrNull!;
    expect(broad.tracks, hasLength(size));
    final broadMs = watch.elapsedMilliseconds;
    watch.reset();
    final exact = (await search.search('stress song 42')).dataOrNull!;
    expect(exact.tracks.first.id, 't42');
    final exactMs = watch.elapsedMilliseconds;
    for (final query in ['%', '_', '!']) {
      expect((await search.search(query)).dataOrNull!.tracks, isEmpty);
    }
    await db.into(db.tracks).insert(track(size, title: '100%_Live!'));
    for (final query in ['%', '_', '!']) {
      expect(
        (await search.search(query)).dataOrNull!.tracks.single.id,
        't$size',
      );
    }
    debugPrintSynchronously(
      '10,000 tracks, browse ${browseMs}ms, broad ${broadMs}ms, exact ${exactMs}ms',
    );
  });

  test('sync 1,205 tracks then resume failed changes without pruning early', () async {
    const size = 1205;
    listing = List.generate(size, (index) => audio('a$index'));
    final watch = Stopwatch()..start();
    await sync();
    final initialMs = watch.elapsedMilliseconds;
    expect(listingOffsets, List.generate(13, (index) => index * 100));
    expect(mediaRequests, hasLength(size));
    expect(await library.watchAllTracks().first, hasLength(size));
    expect((await library.watchAllAlbums().first).single.trackCount, size);
    expect((await library.watchAllArtists().first).single.trackCount, size);

    watch.reset();
    mediaRequests.clear();
    listingOffsets.clear();
    await sync();
    final unchangedMs = watch.elapsedMilliseconds;
    expect(mediaRequests, isEmpty);
    expect(listingOffsets, hasLength(13));

    listing
      ..removeLast()
      ..[0] = audio('a0', checksum: 'changed')
      ..add(audio('new'));
    failingMedia.add('new');
    mediaRequests.clear();
    final failed = await library.syncLibrary(
      rootFolderId: 'music',
      rootFolderName: 'Music',
    );
    expect(failed.isFailure, isTrue);
    expect(mediaRequests, ['a0', 'new']);
    final interrupted = await library.getLastSyncSession();
    expect(interrupted?.phase, SyncPhase.failed);
    expect(
      (await library.getTrackByDriveFileId('a1204')).dataOrNull,
      isNotNull,
    );

    failingMedia.clear();
    listingOffsets.clear();
    mediaRequests.clear();
    expect((await library.resumeSync()).isSuccess, isTrue);
    expect(listingOffsets, List.generate(13, (index) => index * 100));
    expect(mediaRequests, ['new']);
    final resumed = await library.getLastSyncSession();
    expect(resumed?.phase, SyncPhase.complete);
    expect(resumed?.filesAdded, 1);
    expect(resumed?.filesUpdated, 1);
    expect(resumed?.filesRemoved, 1);
    expect(await library.watchAllTracks().first, hasLength(size));
    expect((await library.watchAllArtists().first).single.trackCount, size);
    debugPrintSynchronously(
      '1,205 tracks over 13 pages, initial ${initialMs}ms, unchanged ${unchangedMs}ms',
    );
  });

  test(
    'non-Latin albums and artists retain their identity and are searchable',
    () async {
      listing = [audio('a'), audio('b'), audio('c')];
      extractor.customMetadata.addAll({
        'a.mp3': const ParsedAudioMetadata(
          title: '夜空',
          artist: '青葉市子',
          album: '檻髪',
          durationMs: 180000,
          format: 'MP3',
          fileSize: 3,
        ),
        'b.mp3': const ParsedAudioMetadata(
          title: '朝日',
          artist: '坂本龍一',
          album: '音楽図鑑',
          durationMs: 180000,
          format: 'MP3',
          fileSize: 3,
        ),
        'c.mp3': const ParsedAudioMetadata(
          title: "Don't Stop",
          artist: 'Control Artist',
          album: 'Control Album',
          durationMs: 180000,
          format: 'MP3',
          fileSize: 3,
        ),
      });
      await sync();
      final tracks = await library.watchAllTracks().first;
      final nonLatin = tracks.where((track) => track.id != 'track_c').toList();
      expect(nonLatin.map((track) => track.normalizedTitle).toSet(), {
        '夜空',
        '朝日',
      });
      expect(nonLatin.map((track) => track.artistId).toSet(), {
        'artist_青葉市子',
        'artist_坂本龍一',
      });
      expect(nonLatin.map((track) => track.albumId).toSet(), {
        'album_檻髪::青葉市子',
        'album_音楽図鑑::坂本龍一',
      });
      expect(await library.watchAllAlbums().first, hasLength(3));
      expect(await library.watchAllArtists().first, hasLength(3));
      expect(
        (await search.search('夜空')).dataOrNull!.tracks.single.id,
        'track_a',
      );
      expect(
        (await search.search('青葉市子')).dataOrNull!.artists.single.name,
        '青葉市子',
      );
      expect((await search.search('檻髪')).dataOrNull!.albums.single.title, '檻髪');

      await (db.update(
        db.tracks,
      )..where((row) => row.id.equals('track_a'))).write(
        const TracksCompanion(
          normalizedTitle: Value(''),
          artistId: Value('artist_'),
        ),
      );
      mediaRequests.clear();
      await sync();
      expect(mediaRequests, ['a']);
      expect(
        (await library.getTrackById('track_a')).dataOrNull!.artistId,
        'artist_青葉市子',
      );
      expect(
        (await library.getTrackById('track_a')).dataOrNull!.normalizedTitle,
        '夜空',
      );
      expect(
        (await search.search("Don't Stop")).dataOrNull!.tracks.single.id,
        'track_c',
      );
      expect(
        (await search.search('Dont Stop')).dataOrNull!.tracks.single.id,
        'track_c',
      );
    },
  );

  test(
    'untagged artists with a common prefix keep distinct same-title releases',
    () async {
      listing = [audio('a'), audio('b')];
      extractor.customMetadata.addAll({
        'a.mp3': const ParsedAudioMetadata(
          title: 'Alpha Song',
          artist: 'The Band',
          album: 'Live',
          durationMs: 180000,
          format: 'MP3',
          fileSize: 3,
        ),
        'b.mp3': const ParsedAudioMetadata(
          title: 'Beta Song',
          artist: 'The Bandits',
          album: 'Live',
          durationMs: 180000,
          format: 'MP3',
          fileSize: 3,
        ),
      });
      await sync();
      final albums = await library.watchAllAlbums().first;
      expect(
        albums.map((album) => album.artistName),
        unorderedEquals(['The Band', 'The Bandits']),
      );
      expect(albums.map((album) => album.trackCount), everyElement(1));

      final band = albums.singleWhere(
        (album) => album.artistName == 'The Band',
      );
      await (db.update(
        db.tracks,
      )..where((row) => row.id.equals('track_b'))).write(
        TracksCompanion(
          albumId: Value(band.id),
          albumArtist: const Value('The Band'),
          rawMetadataJson: const Value('{"albumArtist":null}'),
        ),
      );
      mediaRequests.clear();
      await sync();
      expect(mediaRequests, ['b']);
      expect(
        (await library.watchAllAlbums().first).map((album) => album.trackCount),
        everyElement(1),
      );
    },
  );

  test('artist counts use the actual library even when stored aggregates are stale', () async {
    listing = [audio('a'), audio('b')];
    await sync();
    await db
        .update(db.artists)
        .write(
          const ArtistsCompanion(trackCount: Value(0), albumCount: Value(0)),
        );
    final artist = (await library.watchAllArtists().first).single;
    expect(artist.trackCount, 2);
    expect(artist.albumCount, 1);
    expect((await library.watchArtist(artist.id).first)!.artist.trackCount, 2);
    expect(
      (await search.search('Test Artist'))
          .dataOrNull!
          .artists
          .single
          .trackCount,
      2,
    );
  });

  test(
    'artist details rank songs and separate albums with guest tracks',
    () async {
      listing = [audio('a'), audio('b'), audio('c')];
      extractor.customMetadata.addAll({
        'a.mp3': const ParsedAudioMetadata(
          title: 'Alpha',
          artist: 'Solo Artist',
          album: 'Solo Release',
          durationMs: 180000,
          format: 'MP3',
          fileSize: 3,
        ),
        'b.mp3': const ParsedAudioMetadata(
          title: 'Guest Track',
          artist: 'Solo Artist',
          albumArtist: 'Other Artist',
          album: 'Other Release',
          durationMs: 180000,
          format: 'MP3',
          fileSize: 3,
        ),
        'c.mp3': const ParsedAudioMetadata(
          title: 'Other Track',
          artist: 'Other Artist',
          album: 'Other Release',
          durationMs: 180000,
          format: 'MP3',
          fileSize: 3,
        ),
      });
      await sync();
      final artist = (await library.watchAllArtists().first).singleWhere(
        (artist) => artist.name == 'Solo Artist',
      );
      final states = StreamIterator(library.watchArtist(artist.id));
      addTearDown(states.cancel);
      expect(await states.moveNext(), isTrue);
      expect(states.current!.albums.single.title, 'Solo Release');
      expect(states.current!.appearances.single.title, 'Other Release');
      expect(states.current!.artist.albumCount, 1);
      expect(states.current!.topTracks.map((track) => track.title), [
        'Alpha',
        'Guest Track',
      ]);
      await db
          .into(db.recentlyPlayed)
          .insert(
            RecentlyPlayedCompanion.insert(
              id: 'played_guest',
              trackId: 'track_b',
              playedAt: DateTime.utc(2026),
            ),
          );
      expect(await states.moveNext(), isTrue);
      expect(states.current!.topTracks.map((track) => track.title), [
        'Guest Track',
        'Alpha',
      ]);
    },
  );

  test('a track-only change updates an open album and artist', () async {
    listing = [audio('a')];
    await sync();
    final album = (await library.watchAllAlbums().first).single;
    final artist = (await library.watchAllArtists().first).single;
    final albumStates = <bool>[];
    final artistStates = <bool>[];
    final albums = library.watchAlbum(album.id).listen((data) {
      albumStates.add(data!.tracks.single.isPinnedOffline);
    });
    final artists = library.watchArtist(artist.id).listen((data) {
      artistStates.add(data!.topTracks.single.isPinnedOffline);
    });
    addTearDown(albums.cancel);
    addTearDown(artists.cancel);
    for (
      var tries = 0;
      tries < 100 && (albumStates.isEmpty || artistStates.isEmpty);
      tries++
    ) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    expect(albumStates, [false]);
    expect(artistStates, [false]);
    await (db.update(db.tracks)..where((row) => row.id.equals('track_a')))
        .write(const TracksCompanion(isPinnedOffline: Value(true)));
    expect(
      (await library.watchAllTracks().first).single.isPinnedOffline,
      isTrue,
    );
    for (
      var tries = 0;
      tries < 100 && (albumStates.length < 2 || artistStates.length < 2);
      tries++
    ) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    expect(albumStates, [false, true]);
    expect(artistStates, [false, true]);
    expect(
      (await library.watchAlbum(album.id).first)!.tracks.single.isPinnedOffline,
      isTrue,
    );
  });

  test(
    'a visited search refreshes after playlist creation and deletion',
    () async {
      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          searchRepositoryProvider.overrideWithValue(search),
        ],
      );
      addTearDown(container.dispose);
      container.read(searchQueryStateProvider.notifier).state =
          'Stress Playlist';
      expect(
        (await container.read(searchResultsProvider.future)).playlists,
        isEmpty,
      );
      final playlist = (await playlists.createPlaylist('Stress Playlist'))
          .dataOrNull!;
      await container.pump();
      expect(
        (await container.read(searchResultsProvider.future))
            .playlists
            .single
            .id,
        playlist,
      );
      expect((await playlists.deletePlaylist(playlist)).isSuccess, isTrue);
      await container.pump();
      expect(
        (await container.read(searchResultsProvider.future)).playlists,
        isEmpty,
      );
    },
  );

  test('playlist row removal preserves other copies of the song', () async {
    await db.into(db.tracks).insert(track(0));
    final playlist = (await playlists.createPlaylist('Stress Playlist'))
        .dataOrNull!;
    final adds = await Future.wait(
      List.generate(24, (_) => playlists.addTrackToPlaylist(playlist, 't0')),
    );
    expect(adds.every((result) => result.isSuccess), isTrue);
    final entries = await playlists.watchPlaylistEntries(playlist).first;
    expect(entries, hasLength(24));
    expect(
      (await playlists.removePlaylistEntry(playlist, entries[3].id)).isSuccess,
      isTrue,
    );
    final remaining = await playlists.watchPlaylistEntries(playlist).first;
    expect(
      remaining.map((entry) => entry.id),
      entries.map((entry) => entry.id).where((id) => id != entries[3].id),
    );
    expect((await playlists.watchPlaylists().first).single.trackCount, 23);
    expect(
      (await playlists.removeTrackFromPlaylist(playlist, 't0')).isSuccess,
      isTrue,
    );
    expect(await playlists.watchPlaylistTracks(playlist).first, isEmpty);
  });

  test('concurrent favorite toggles serialize all operations', () async {
    await db.into(db.tracks).insert(track(0));
    final favorite = FavoriteRepositoryImpl(database: db);
    final results = await Future.wait(
      List.generate(20, (_) => favorite.toggleFavorite('t0')),
    );
    expect(results.where((result) => result.isSuccess), hasLength(20));
    expect(results.where((result) => result.isFailure), isEmpty);
    expect(await favorite.watchIsFavorite('t0').first, isFalse);
  });

  test('offline pin reports failure and can retry the download', () async {
    listing = [audio('a')];
    await sync();
    failingMedia.add('a');
    expect((await cache.pinTrackOffline('track_a')).isFailure, isTrue);
    expect((await db.select(db.cacheEntries).getSingle()).state, 'failed');
    expect(await cache.getCachedAudioFile('track_a'), isNull);
    final failed = (await library.getTrackById('track_a')).dataOrNull!;
    expect(failed.isPinnedOffline, isFalse);
    expect(failed.isCached, isFalse);

    failingMedia.clear();
    expect((await cache.pinTrackOffline('track_a')).isSuccess, isTrue);
    final pinned = (await library.getTrackById('track_a')).dataOrNull!;
    expect(pinned.isPinnedOffline, isTrue);
    expect(pinned.isCached, isTrue);
    expect(
      (await db.select(db.cacheEntries).getSingle()).isPinnedOffline,
      isTrue,
    );
  });

  test(
    'offline cache rejects same-size bytes with the wrong Drive checksum',
    () async {
      listing = [audio('a', checksum: 'd16fb36f0911f878998c136191af705e')];
      mediaBody = 'xyz';
      await sync();
      final indexed = (await library.getTrackById('track_a')).dataOrNull!;
      mediaBody = 'abc';
      expect((await cache.getOrDownloadTrack(indexed)).isFailure, isTrue);
      expect(await cache.isTrackCached(indexed.id), isFalse);
      expect((await db.select(db.cacheEntries).getSingle()).state, 'failed');
      mediaBody = 'xyz';
      final cached = await cache.getOrDownloadTrack(indexed);
      expect(await cached.dataOrNull!.readAsString(), 'xyz');
      expect((await cache.pinTrackOffline(indexed.id)).isSuccess, isTrue);

      listing = [audio('a', checksum: '900150983cd24fb0d6963f7d28e17f72')];
      final refresh = await library.syncFromSavedFolder();
      expect(refresh.isFailure, isTrue);
      expect(
        await (await cache.getCachedAudioFile(indexed.id))!.readAsString(),
        'xyz',
      );
      mediaBody = 'abc';
      expect((await library.resumeSync()).isSuccess, isTrue);
      expect(
        await (await cache.getCachedAudioFile(indexed.id))!.readAsString(),
        'abc',
      );
    },
  );

  test('30 replays preserve older distinct recently played songs', () async {
    await db.batch((batch) {
      batch.insertAll(db.tracks, List.generate(12, track));
      batch.insertAll(db.recentlyPlayed, [
        for (var i = 0; i < 41; i++)
          RecentlyPlayedCompanion.insert(
            id: 'recent$i',
            trackId: 't${i < 11 ? i + 1 : 0}',
            playedAt: timestamp.add(Duration(seconds: i)),
          ),
      ]);
    });
    final history = RecentlyPlayedRepositoryImpl(database: db);
    final recent = (await history.watchRecentlyPlayed().first).map((t) => t.id);
    expect(recent, ['t0', for (var i = 11; i > 0; i--) 't$i']);
    expect(await history.watchRecentlyPlayed(limit: 3).first, hasLength(3));
  });
}
