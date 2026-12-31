import 'dart:convert';

import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:musii/app/bootstrap/providers.dart';
import 'package:musii/app/theme/app_theme.dart';
import 'package:musii/core/database/app_database.dart';
import 'package:musii/features/library/domain/entities/music_entities.dart';
import 'package:musii/features/library/presentation/pages/library_page.dart';
import 'package:musii/features/library/presentation/providers/home_feed_provider.dart';
import 'package:musii/features/playback/domain/entities/playback_repository.dart';
import 'package:musii/features/playback/domain/entities/playback_state.dart';
import 'package:musii/features/playlist_import/data/file_playlist_source.dart';
import 'package:musii/features/playlist_import/data/playlist_import_coordinator.dart';
import 'package:musii/features/playlist_import/data/spotify_playlist_source.dart';
import 'package:musii/features/playlist_import/domain/playlist_import.dart';
import 'package:musii/features/playlist_import/presentation/playlist_import_providers.dart';
import 'package:musii/features/playlists/presentation/pages/playlist_detail_page.dart';

class _TestFileSource extends FilePlaylistSource {
  @override
  Future<List<ImportSnapshot>> read(PlaylistFile input) async =>
      FilePlaylistSource.parse(input);
}

class _Playback extends Fake implements PlaybackRepository {
  final queues = <List<Track>>[];

  @override
  Future<void> playCollection(
    List<Track> tracks, {
    required int startIndex,
    required bool shuffle,
  }) async {
    queues.add(tracks);
  }
}

Future<void> waitForText(WidgetTester tester, String label) async {
  for (var count = 0; count < 60; count++) {
    await tester.pump(const Duration(milliseconds: 100));
    if (find.text(label).evaluate().isNotEmpty) return;
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
  }
  expect(find.text(label), findsWidgets);
}

void main() {
  for (final dark in [false, true]) {
    testWidgets(
      'Library file flow reaches the real playlist at 360dp in ${dark ? 'dark' : 'light'} mode',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(360, 800);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final db = AppDatabase(NativeDatabase.memory());
        final spotify = SpotifyPlaylistSource(approved: false);
        final player = _Playback();
        final router = GoRouter(
          initialLocation: '/library',
          routes: [
            GoRoute(
              path: '/library',
              builder: (_, _) => const LibraryPage(
                initialCategory: LibraryCategory.playlists,
                scopedSource: HomeSource.all,
              ),
              routes: [
                GoRoute(
                  path: 'playlist/:id',
                  builder: (_, state) => PlaylistDetailPage(
                    playlistId: state.pathParameters['id']!,
                  ),
                ),
              ],
            ),
          ],
        );
        addTearDown(router.dispose);
        addTearDown(spotify.dispose);
        addTearDown(db.close);
        final coordinator = PlaylistImportCoordinator(
          database: db,
          youtubeSearch: (song, _) async => song.title == 'Fictional Light'
              ? [
                  const Track(
                    id: 'youtube_FictionalA1',
                    youtubeVideoId: 'FictionalA1',
                    sourceId: 'source_youtube_music',
                    title: 'Fictional Light',
                    normalizedTitle: 'fictional light',
                    artistName: 'Sample Artist',
                    durationMs: 200000,
                  ),
                ]
              : [],
          driveSearch: (_, _) async => [],
          eligible: (track) async => track,
          saveYouTube: (tracks) async {
            for (final track in tracks) {
              await db
                  .into(db.tracks)
                  .insert(
                    TracksCompanion.insert(
                      id: track.id,
                      title: track.title,
                      normalizedTitle: track.normalizedTitle,
                      sourceId: track.sourceId,
                      youtubeVideoId: Value(track.youtubeVideoId),
                      createdAt: DateTime(2026),
                      updatedAt: DateTime(2026),
                    ),
                  );
            }
          },
          driveScope: () => null,
          spotifyOwner: () => null,
          remoteSession: () => null,
        );
        await tester.runAsync(() => coordinator.ready);
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              currentUserProvider.overrideWith((ref) => Stream.value(null)),
              playerStateProvider.overrideWith(
                (ref) =>
                    Stream.value(const PlayerStateSnapshot(isPlaying: true)),
              ),
              playbackRepositoryProvider.overrideWithValue(player),
              playlistImportProvider.overrideWithValue(coordinator),
              spotifyPlaylistSourceProvider.overrideWithValue(spotify),
              playlistFileSourceProvider.overrideWithValue(_TestFileSource()),
              playlistFilePickerProvider.overrideWithValue(
                () async => (
                  name: 'Test Playlist.csv',
                  bytes: Uint8List.fromList(
                    utf8.encode(
                      'title,artist,duration_ms\nFictional Light,Sample Artist,200000\nUnknown Song,Sample Artist,200000',
                    ),
                  ),
                ),
              ),
            ],
            child: CupertinoApp.router(
              theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
              routerConfig: router,
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: TextScaler.linear(dark ? 1.4 : 1)),
                child: child!,
              ),
            ),
          ),
        );
        await waitForText(tester, 'No Playlists Yet');
        await tester.tap(find.bySemanticsLabel('Add Playlist').first);
        await tester.pumpAndSettle();
        expect(find.text('New Playlist'), findsOneWidget);
        await tester.tap(find.text('Import Playlist'));
        await tester.pumpAndSettle();
        expect(
          find.textContaining('Unavailable in this build'),
          findsOneWidget,
        );
        await tester.tap(find.text('Import from File'));
        await waitForText(tester, 'Playlist preview');
        await tester.pumpAndSettle();
        await tester.tap(find.text('Continue'));
        await waitForText(tester, 'Import settings');
        await tester.pumpAndSettle();
        expect(find.text('Find Matches'), findsOneWidget);
        await tester.tap(find.text('Find Matches'));
        await waitForText(tester, 'Review import');
        await tester.pumpAndSettle();
        expect(player.queues, isEmpty);
        await tester.tap(find.text('Import 1 Song'));
        await tester.pumpAndSettle();
        expect(find.textContaining('1 songs will be kept'), findsOneWidget);
        await tester.tap(find.text('Save Playlist'));
        await waitForText(tester, 'Import complete');
        await tester.pumpAndSettle();
        expect(find.text('1 songs added'), findsOneWidget);
        await tester.tap(find.text('Open Playlist'));
        await waitForText(tester, 'Imported from file');
        await tester.pumpAndSettle();
        expect(
          router.routerDelegate.currentConfiguration.last.matchedLocation,
          startsWith('/library/playlist/'),
        );
        expect(find.text('Unknown Song'), findsNothing);
        await tester.tap(find.text('Play'));
        await tester.pump();
        expect(player.queues.single.map((track) => track.title), [
          'Fictional Light',
        ]);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
      },
    );
  }
}
