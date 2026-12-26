import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:musii/app/bootstrap/providers.dart';
import 'package:musii/core/constants/app_constants.dart';
import 'package:musii/core/database/app_database.dart';
import 'package:musii/core/result/result.dart';
import 'package:musii/features/authentication/domain/entities/auth_user.dart';
import 'package:musii/features/cache/domain/entities/cache_entry.dart';
import 'package:musii/features/last_fm/presentation/providers/last_fm_providers.dart';
import 'package:musii/features/library/domain/entities/music_entities.dart';
import 'package:musii/features/library/domain/entities/sync_progress.dart';
import 'package:musii/features/library/presentation/pages/home_page.dart';
import 'package:musii/features/library/presentation/pages/library_page.dart';
import 'package:musii/features/library/presentation/widgets/home_sections.dart';
import 'package:musii/features/library/presentation/widgets/song_row.dart';
import 'package:musii/features/playback/domain/entities/playback_repository.dart';
import 'package:musii/features/playback/domain/entities/playback_state.dart';
import 'package:musii/features/playlists/domain/entities/playlist.dart';
import 'package:musii/features/search/presentation/pages/search_page.dart';
import 'package:musii/features/settings/presentation/pages/settings_page.dart';

class _MusicLibrary extends Mock implements MusicLibraryRepository {}

class _Playback extends Mock implements PlaybackRepository {}

class _Cache extends Mock implements CacheRepository {}

void main() {
  setUp(() {
    const catalog = MethodChannel('musii/youtube_music');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
      catalog,
      (_) async => {'sections': <Object>[]},
    );
    addTearDown(() => messenger.setMockMethodCallHandler(catalog, null));
  });

  const sampleTrack = Track(
    id: 't_home_1',
    driveFileId: 'df_1',
    sourceId: 'src_1',
    title: 'Ride on Time',
    normalizedTitle: 'ride on time',
    artistName: 'Tatsuro Yamashita',
    albumName: 'Ride on Time',
    format: 'FLAC',
  );

  const sampleAlbum = Album(
    id: 'alb_1',
    title: 'Ride on Time',
    normalizedTitle: 'ride on time',
    artistName: 'Tatsuro Yamashita',
    trackCount: 9,
  );

  const sampleArtist = Artist(
    id: 'art_1',
    name: 'Tatsuro Yamashita',
    normalizedName: 'tatsuro yamashita',
    trackCount: 9,
    albumCount: 1,
  );

  const testUser = AuthUser(
    id: 'usr_1',
    email: 'audiophile@musii.app',
    displayName: 'City Pop Fan',
  );

  group('HomePage', () {
    testWidgets(
      'renders dynamic greeting and library sections with real data',
      (tester) async {
        tester.view.physicalSize = const Size(1080, 2400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              playerStateProvider.overrideWith(
                (ref) => Stream.value(
                  const PlayerStateSnapshot(
                    currentTrack: sampleTrack,
                    duration: Duration(seconds: 240),
                    position: Duration(seconds: 60),
                    isPlaying: true,
                  ),
                ),
              ),
              currentUserProvider.overrideWith((ref) => Stream.value(testUser)),
              playbackHistoryProvider.overrideWith(
                (ref) =>
                    Stream.value([(track: sampleTrack, resumePosition: null)]),
              ),
              favoriteTracksProvider.overrideWith(
                (ref) => Stream.value([sampleTrack]),
              ),
              allTracksProvider('recent')
                  .overrideWith((ref) => Stream.value([sampleTrack])),
              allTracksProvider(null)
                  .overrideWith((ref) => Stream.value([sampleTrack])),
              allAlbumsProvider.overrideWith(
                (ref) => Stream.value([sampleAlbum]),
              ),
              allArtistsProvider.overrideWith(
                (ref) => Stream.value([sampleArtist]),
              ),
              drivePlaylistsProvider.overrideWith((ref) => Stream.value([])),
              playlistsProvider.overrideWith((ref) => Stream.value([])),
            ],
            child: const CupertinoApp(home: HomePage()),
          ),
        );

        await tester.pumpAndSettle();

        final expectedGreeting = AppGreeting.getGreeting();
        expect(find.text(expectedGreeting), findsWidgets);
        expect(find.text('Your music, your way.'), findsNothing);
        expect(find.text('Continue Listening'), findsOneWidget);
        expect(find.text('Recently Played'), findsOneWidget);
        expect(find.text('Favorites'), findsOneWidget);
        expect(find.text('Recently Added'), findsOneWidget);
        expect(find.text('Albums'), findsOneWidget);
        expect(find.text('Artists'), findsOneWidget);

        final favorites = find.widgetWithText(HomeSectionHeader, 'Favorites');
        await tester.tap(
          find.descendant(of: favorites, matching: find.text('See All')),
        );
        await tester.pumpAndSettle();
        expect(
          find.widgetWithText(CupertinoNavigationBar, 'Favorites'),
          findsOneWidget,
        );
        expect(find.byType(SongRow), findsOneWidget);
      },
    );

    testWidgets(
      'Tapping profile avatar opens AccountInfoSheet with library statistics and Drive status',
      (tester) async {
        tester.view.physicalSize = const Size(1080, 2400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final library = _MusicLibrary();
        final progress = StreamController<SyncProgress>();
        addTearDown(progress.close);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              musicLibraryRepositoryProvider.overrideWithValue(library),
              syncProgressProvider.overrideWith((ref) => progress.stream),
              savedMusicSourceProvider.overrideWith((ref) async => null),
              playerStateProvider.overrideWith(
                (ref) => Stream.value(const PlayerStateSnapshot()),
              ),
              currentUserProvider.overrideWith((ref) => Stream.value(testUser)),
              playbackHistoryProvider.overrideWith(
                (ref) =>
                    Stream.value([(track: sampleTrack, resumePosition: null)]),
              ),
              favoriteTracksProvider.overrideWith(
                (ref) => Stream.value([sampleTrack]),
              ),
              allTracksProvider('recent')
                  .overrideWith((ref) => Stream.value([sampleTrack])),
              allTracksProvider(null)
                  .overrideWith((ref) => Stream.value([sampleTrack])),
              allAlbumsProvider.overrideWith(
                (ref) => Stream.value([sampleAlbum]),
              ),
              allArtistsProvider.overrideWith(
                (ref) => Stream.value([sampleArtist]),
              ),
              drivePlaylistsProvider.overrideWith((ref) => Stream.value([])),
              playlistsProvider.overrideWith((ref) => Stream.value([])),
            ],
            child: const CupertinoApp(home: HomePage()),
          ),
        );

        await tester.pumpAndSettle();

        // Find and tap profile avatar in the upper right
        await tester.tap(find.byIcon(CupertinoIcons.person_fill));
        await tester.pumpAndSettle();

        // Verify AccountInfoSheet is open with user info and library statistics
        expect(find.text('City Pop Fan'), findsOneWidget);
        expect(find.text('audiophile@musii.app'), findsOneWidget);
        expect(find.text('MUSIC LIBRARY'), findsOneWidget);
        expect(find.text('GOOGLE DRIVE STATUS'), findsOneWidget);
        expect(find.text('Total Songs'), findsOneWidget);
        expect(find.text('Total Albums'), findsOneWidget);
        expect(find.text('Total Artists'), findsOneWidget);
        expect(find.text('Sync Library Now'), findsOneWidget);

        progress.add(
          const SyncProgress(
            phase: SyncPhase.extractingMetadata,
            filesDiscovered: 7,
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Syncing Library…'));
        await tester.pumpAndSettle();
        expect(find.text('Files Discovered'), findsOneWidget);
        expect(find.text('7'), findsOneWidget);
        verifyNever(() => library.syncFromSavedFolder());
      },
    );

    testWidgets(
      'renders Select Music Folder empty state when signed in with no data',
      (tester) async {
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              playerStateProvider.overrideWith(
                (ref) => Stream.value(const PlayerStateSnapshot()),
              ),
              currentUserProvider.overrideWith((ref) => Stream.value(testUser)),
              playbackHistoryProvider.overrideWith((ref) => Stream.value([])),
              favoriteTracksProvider.overrideWith((ref) => Stream.value([])),
              allTracksProvider('recent')
                  .overrideWith((ref) => Stream.value([])),
              allTracksProvider(null).overrideWith((ref) => Stream.value([])),
              allAlbumsProvider.overrideWith((ref) => Stream.value([])),
              allArtistsProvider.overrideWith((ref) => Stream.value([])),
              drivePlaylistsProvider.overrideWith((ref) => Stream.value([])),
              playlistsProvider.overrideWith((ref) => Stream.value([])),
            ],
            child: const CupertinoApp(home: HomePage()),
          ),
        );

        await tester.pumpAndSettle();

        await tester.tap(find.text('Google Drive'));
        await tester.pumpAndSettle();
        expect(find.text('Select Music Folder'), findsOneWidget);
      },
    );
  });

  group('LibraryPage', () {
    testWidgets(
      'renders segmented control with Albums, Artists, Songs, Playlists',
      (tester) async {
        tester.view.physicalSize = const Size(1080, 2400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              playerStateProvider.overrideWith(
                (ref) => Stream.value(const PlayerStateSnapshot()),
              ),
              allAlbumsProvider.overrideWith(
                (ref) => Stream.value([sampleAlbum]),
              ),
              allArtistsProvider.overrideWith(
                (ref) => Stream.value([sampleArtist]),
              ),
              allTracksProvider(null)
                  .overrideWith((ref) => Stream.value([sampleTrack])),
              allTracksProvider('title')
                  .overrideWith((ref) => Stream.value([sampleTrack])),
              playlistsProvider.overrideWith(
                (ref) => Stream.value([
                  Playlist(
                    id: 'pl_1',
                    name: 'Summer Vibes',
                    trackCount: 5,
                    createdAt: DateTime.now(),
                    updatedAt: DateTime.now(),
                  ),
                ]),
              ),
              playlistTracksProvider('pl_1')
                  .overrideWith((ref) => Stream.value([])),
            ],
            child: const CupertinoApp(home: LibraryPage()),
          ),
        );

        await tester.pumpAndSettle();

        expect(find.text('Library'), findsWidgets);
        expect(find.text('Albums'), findsOneWidget);
        expect(find.text('Artists'), findsOneWidget);
        expect(find.text('Songs'), findsOneWidget);
        expect(find.text('Playlists'), findsOneWidget);

        // Default tab is Albums: sampleAlbum is rendered
        expect(find.text('Ride on Time'), findsWidgets);

        // Switch to Artists tab
        await tester.tap(find.text('Artists'));
        await tester.pumpAndSettle();
        expect(find.text('Tatsuro Yamashita'), findsOneWidget);

        // Switch to Playlists tab
        await tester.tap(find.text('Playlists'));
        await tester.pumpAndSettle();
        expect(find.text('Summer Vibes'), findsOneWidget);

        // Unmount and flush pending Drift query cleanup timers
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(milliseconds: 100));
      },
    );

    testWidgets('filter and sort songs before building the playback queue', (
      tester,
    ) async {
      final playback = _Playback();
      final second = sampleTrack.copyWith(
        id: 'second',
        title: 'Wonder',
        normalizedTitle: 'wonder',
      );
      final third = sampleTrack.copyWith(
        id: 'third',
        title: 'Dream',
        albumName: 'Other album',
      );
      when(
        () => playback.playTrack(
          second,
          queue: [second, sampleTrack],
          queueIndex: 0,
        ),
      ).thenAnswer((_) async {});
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            playerStateProvider.overrideWith(
              (ref) => Stream.value(const PlayerStateSnapshot()),
            ),
            playbackRepositoryProvider.overrideWithValue(playback),
            allAlbumsProvider.overrideWith((ref) => Stream.value([])),
            allArtistsProvider.overrideWith((ref) => Stream.value([])),
            allTracksProvider(
              null,
            ).overrideWith((ref) => Stream.value([sampleTrack, second, third])),
            drivePlaylistsProvider.overrideWith((ref) => Stream.value([])),
            playlistsProvider.overrideWith((ref) => Stream.value([])),
          ],
          child: const CupertinoApp(
            home: LibraryPage(initialCategory: LibraryCategory.songs),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byType(CupertinoSearchTextField),
        'ride on time',
      );
      await tester.pumpAndSettle();
      expect(find.text('Dream'), findsNothing);
      await tester.tap(find.text('Sort'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Z–A'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Wonder'));
      verify(
        () => playback.playTrack(
          second,
          queue: [second, sampleTrack],
          queueIndex: 0,
        ),
      ).called(1);

      await tester.enterText(
        find.byType(CupertinoSearchTextField),
        'no matching album',
      );
      await tester.pumpAndSettle();
      expect(find.text('No matching items'), findsOneWidget);
    });
  });

  group('SearchPage', () {
    testWidgets('renders search text field and debounced search UI', (
      tester,
    ) async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            playerStateProvider.overrideWith(
              (ref) => Stream.value(const PlayerStateSnapshot()),
            ),
            searchQueryStateProvider.overrideWith(() => SearchQueryNotifier()),
          ],
          child: const CupertinoApp(home: SearchPage()),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('Search'), findsOneWidget);
      expect(find.byType(CupertinoSearchTextField), findsOneWidget);
    });
  });

  group('SettingsPage', () {
    testWidgets('active Drive sync opens live stats from Settings', (
      tester,
    ) async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final library = _MusicLibrary();
      final progress = StreamController<SyncProgress>();
      addTearDown(progress.close);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            currentUserProvider.overrideWith((ref) => Stream.value(testUser)),
            cacheSizeProvider.overrideWith((ref) => Stream.value(0)),
            lastFmAccountProvider.overrideWith((ref) => Stream.value(null)),
            musicLibraryRepositoryProvider.overrideWithValue(library),
            syncProgressProvider.overrideWith((ref) => progress.stream),
          ],
          child: const CupertinoApp(home: SettingsPage()),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Music Sources'));
      await tester.pumpAndSettle();
      expect(find.text('Sync Library Now'), findsOneWidget);

      progress.add(
        const SyncProgress(phase: SyncPhase.scanning, filesDiscovered: 13),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      final sync = find.text('Syncing Library…');
      await tester.ensureVisible(sync);
      await tester.tap(sync);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Files Discovered'), findsOneWidget);
      expect(find.text('13'), findsOneWidget);
      verifyNever(() => library.syncFromSavedFolder());

      progress.add(
        const SyncProgress(phase: SyncPhase.complete, filesDiscovered: 13),
      );
      await tester.pumpAndSettle();
      expect(find.text('Library Synced'), findsOneWidget);
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();
      expect(find.text('Sync Library Now'), findsOneWidget);
    });

    testWidgets(
      'renders Playback, Storage & Cache, Google Drive, and About Cupertino sections',
      (tester) async {
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);
        final cache = _Cache();
        final downloads = StreamController<List<OfflineDownload>>();
        addTearDown(downloads.close);
        when(cache.watchOfflineDownloads).thenAnswer((_) => downloads.stream);
        when(() => cache.unpinTrackOffline(sampleTrack.id))
            .thenAnswer((_) async {
              downloads.add([]);
              return const Success(null);
            });
        tester.view.physicalSize = const Size(800, 1400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              cacheRepositoryProvider.overrideWithValue(cache),
              currentUserProvider.overrideWith((ref) => Stream.value(null)),
              cacheSizeProvider.overrideWith(
                (ref) => Stream.value(1024 * 1024 * 50),
              ),
              lastFmAccountProvider.overrideWith((ref) => Stream.value(null)),
              allTracksProvider('title')
                  .overrideWith((ref) => Stream.value([sampleTrack])),
            ],
            child: const CupertinoApp(home: SettingsPage()),
          ),
        );

        await tester.pumpAndSettle();

        expect(find.text('Settings'), findsWidgets);
        expect(find.text('Music Sources'), findsOneWidget);
        expect(find.text('Playback'), findsOneWidget);
        expect(find.text('Storage & Cache'), findsOneWidget);
        expect(find.text('Services'), findsOneWidget);
        expect(find.text('Last.fm'), findsOneWidget);
        expect(find.text('Appearance'), findsOneWidget);
        expect(find.text('About'), findsOneWidget);
        expect(find.text('Gapless Playback'), findsOneWidget);
        expect(find.text('Audio Storage Used'), findsOneWidget);
        expect(find.text('Automatic Cache Limit'), findsOneWidget);
        await tester.tap(find.text('Manage Downloads'));
        downloads.add([
          (
            trackId: sampleTrack.id,
            title: sampleTrack.title,
            artist: sampleTrack.artistName,
            bytes: 1024 * 1024 * 50,
          ),
        ]);
        await tester.pumpAndSettle();
        expect(find.text('1 song · 50.0 MB'), findsOneWidget);
        expect(find.text(sampleTrack.title), findsOneWidget);
        await tester.tap(find.byIcon(CupertinoIcons.trash));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Remove'));
        await tester.pumpAndSettle();
        expect(find.text('No Downloaded Songs'), findsOneWidget);
        verify(() => cache.unpinTrackOffline(sampleTrack.id)).called(1);
        await tester.pageBack();
        await tester.pumpAndSettle();

        await tester.tap(find.text('Music Sources'));
        await tester.pumpAndSettle();
        expect(find.text('Google Drive'), findsOneWidget);
        expect(find.text('Connect Google Drive'), findsOneWidget);
        expect(find.text('YouTube Music'), findsOneWidget);
        expect(find.text('Sync with YouTube Music'), findsOneWidget);

        await tester.pageBack();
        await tester.pumpAndSettle();
        await tester.tap(find.text('About'));
        await tester.pumpAndSettle();
        expect(find.text('Musii'), findsOneWidget);
        expect(find.text('blackpiratex.com'), findsOneWidget);
        expect(find.text('blackpirateapps/musii'), findsOneWidget);
        expect(find.text('Open Source Licenses'), findsOneWidget);
      },
    );
  });
}
