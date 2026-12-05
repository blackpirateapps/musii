import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mocktail/mocktail.dart';
import 'package:musii/app/bootstrap/providers.dart';
import 'package:musii/core/database/app_database.dart';
import 'package:musii/core/result/result.dart';
import 'package:musii/features/authentication/domain/entities/auth_user.dart';
import 'package:musii/features/library/domain/entities/music_entities.dart';
import 'package:musii/features/library/presentation/widgets/section_header.dart';
import 'package:musii/features/playback/domain/entities/playback_state.dart';
import 'package:musii/features/playlists/domain/entities/playlist.dart';
import 'package:musii/features/search/data/repositories/search_repository_impl.dart';
import 'package:musii/features/search/presentation/pages/search_page.dart';
import 'package:musii/features/youtube_music/data/youtube_music_repository.dart';
import 'package:musii/features/youtube_music/domain/youtube_music_collection.dart';

class _Catalog extends Mock implements YouTubeMusicRepository {}

class _DriveSearch extends Mock implements SearchRepository {}

void main() {
  testWidgets(
    'searches both sources with one query and applies multiple filters',
    (tester) async {
      tester.view.physicalSize = const Size(440, 1450);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final user = StreamController<AuthUser?>();
      addTearDown(user.close);
      final catalog = _Catalog();
      final local = _DriveSearch();
      const query = 'blue';
      const track = Track(
        id: 'drive_song',
        sourceId: 'drive',
        driveFileId: 'drive_song',
        title: 'Blue Night',
        normalizedTitle: 'blue night',
      );
      const album = Album(id: 'album', title: 'Blue', normalizedTitle: 'blue');
      const artist = Artist(
        id: 'artist',
        name: 'Blue Band',
        normalizedName: 'blue band',
      );
      final playlist = Playlist(
        id: 'playlist',
        name: 'Blue Mix',
        createdAt: DateTime(2026),
        updatedAt: DateTime(2026),
      );

      when(() => local.search(query)).thenAnswer(
        (_) async => Result.success(
          SearchResults(
            tracks: [track],
            albums: [album],
            artists: [artist],
            playlists: [playlist],
          ),
        ),
      );
      when(() => catalog.searchSongs(query)).thenAnswer(
        (_) async => (
          tracks: [track.copyWith(id: 'youtube_song', title: 'Blue Sky')],
          nextPage: null,
        ),
      );
      for (final category in YouTubeMusicCategory.values.skip(1)) {
        when(() => catalog.searchCollections(query, category)).thenAnswer(
          (_) async => (
            collections: <YouTubeMusicCollection>[
              (
                browseId: 'browse_${category.name}',
                category: category,
                title: 'YouTube ${category.label}',
                subtitle: null,
                artworkUrl: null,
              ),
            ],
            nextPage: null,
          ),
        );
      }

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            currentUserProvider.overrideWith((_) => user.stream),
            searchRepositoryProvider.overrideWithValue(local),
            youtubeMusicRepositoryProvider.overrideWithValue(catalog),
            playerStateProvider.overrideWith(
              (_) => Stream.value(const PlayerStateSnapshot()),
            ),
          ],
          child: const CupertinoApp(home: SearchPage()),
        ),
      );
      user.add(const AuthUser(id: 'drive', email: 'drive@example.com'));
      await tester.pumpAndSettle();
      final field = find.byType(CupertinoSearchTextField);
      expect(field, findsOneWidget);
      await tester.enterText(field, query);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();

      double y(String title) => tester.getTopLeft(find.text(title).first).dy;
      expect(y('Google Drive'), lessThan(y('YouTube Music')));
      expect(y('Top Result'), lessThan(y('Blue')));
      expect(y('Blue'), lessThan(y('Songs')));
      expect(y('Songs'), lessThan(y('Albums')));
      expect(y('Albums'), lessThan(y('Artists')));
      expect(y('Artists'), lessThan(y('Playlists')));
      expect(find.text('Blue Sky'), findsWidgets);

      final playlists = find.widgetWithText(SectionHeader, 'Playlists').first;
      await tester.tap(
        find.descendant(of: playlists, matching: find.text('View All')),
      );
      await tester.pumpAndSettle();
      expect(
        find.widgetWithText(CupertinoNavigationBar, 'Playlists'),
        findsOneWidget,
      );
      expect(find.text('Blue Mix'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();

      await tester.tap(find.bySemanticsLabel('Filters'));
      await tester.pumpAndSettle();
      final sheet = find.byType(CupertinoActionSheet);
      for (final title in ['Albums', 'Artists', 'Done']) {
        await tester.tap(
          find.descendant(of: sheet, matching: find.text(title)),
        );
        await tester.pumpAndSettle();
      }
      expect(find.bySemanticsLabel('Filters, 2 active'), findsOneWidget);
      expect(find.text('Top Result'), findsNothing);
      expect(find.text('Blue Night'), findsNothing);
      expect(find.text('Blue Mix'), findsNothing);
      expect(find.text('Blue Band'), findsOneWidget);
      expect(find.text('YouTube Albums'), findsOneWidget);
      expect(find.text('YouTube Artists'), findsOneWidget);

      user.add(null);
      await tester.pumpAndSettle();
      expect(find.text('Google Drive'), findsNothing);
      expect(find.text('YouTube Albums'), findsOneWidget);
      expect(find.text('YouTube Artists'), findsOneWidget);
    },
  );
}
