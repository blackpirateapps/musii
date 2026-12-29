import 'package:drift/native.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:musii/app/bootstrap/providers.dart';
import 'package:musii/core/result/result.dart';
import 'package:musii/core/database/app_database.dart';
import 'package:musii/features/library/domain/entities/music_entities.dart';
import 'package:musii/features/library/presentation/widgets/song_row.dart';
import 'package:musii/features/library/presentation/widgets/track_overflow_sheet.dart';
import 'package:musii/features/library/presentation/widgets/track_selection.dart';
import 'package:musii/features/listenbrainz/data/listenbrainz_api.dart';
import 'package:musii/features/listenbrainz/data/listenbrainz_repository.dart';
import 'package:musii/features/listenbrainz/presentation/listenbrainz_providers.dart';
import 'package:musii/features/listenbrainz/presentation/listenbrainz_settings_page.dart';
import 'package:musii/features/playlists/domain/entities/playlist.dart';
import 'package:musii/features/playlists/domain/repositories/playlist_repository.dart';
import 'package:musii/features/youtube_music/data/youtube_music_client.dart';
import 'package:musii/features/youtube_music/data/youtube_music_repository.dart';
import 'package:musii/features/youtube_music/domain/youtube_music_collection.dart';
import 'package:musii/features/youtube_music/presentation/youtube_music_song_sharing.dart';

class _ListenBrainz extends Mock implements ListenBrainzApi {}

class _Playlists extends Mock implements PlaylistRepository {}

class _Catalog extends Mock implements YouTubeMusicRepository {}

const _track = Track(
  id: 'youtube_dQw4w9WgXcQ',
  sourceId: 'source_youtube_music',
  youtubeVideoId: 'dQw4w9WgXcQ',
  title: 'Floaters',
  normalizedTitle: 'floaters',
  artistName: 'Jimmy Fontanez',
  albumName: 'YouTube Audio Library',
);
const _account = (username: 'listener', needsReconnect: false);
const _query = (
  type: ListenBrainzItemType.track,
  title: 'Floaters',
  artist: 'Jimmy Fontanez',
  release: 'YouTube Audio Library',
);
const _stats = (
  mbid: '8f3471b5-7e6a-48da-86a9-c1c07a0f47ae',
  listens: 12,
  listeners: 3,
);

void main() {
  late _ListenBrainz listenBrainz;
  late _Playlists playlists;
  late _Catalog catalog;
  final playlist = Playlist(
    id: 'night',
    name: 'Late Night',
    trackCount: 24,
    createdAt: DateTime(2026),
    updatedAt: DateTime(2026),
  );

  setUp(() {
    listenBrainz = _ListenBrainz();
    playlists = _Playlists();
    catalog = _Catalog();
    when(() => listenBrainz.getStats(_query)).thenAnswer((_) async => _stats);
  });

  Future<void> openMenu(
    WidgetTester tester, {
    ListenBrainzAccount? account = _account,
    TrackActionContext actionContext = TrackActionContext.nowPlaying,
    YouTubeMusicClient client = const YouTubeMusicClient(),
  }) async {
    await tester.binding.setSurfaceSize(const Size(400, 840));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(database),
          youtubeMusicClientProvider.overrideWithValue(client),
          youtubeMusicRepositoryProvider.overrideWithValue(catalog),
          listenBrainzApiProvider.overrideWithValue(listenBrainz),
          listenBrainzAccountProvider.overrideWith(
            (_) => Stream.value(account),
          ),
          isAlbumFavoriteProvider.overrideWith((_, _) => Stream.value(false)),
          playlistsProvider.overrideWith((_) => Stream.value([playlist])),
          playlistTracksProvider('night').overrideWith((_) => Stream.value([])),
          playlistRepositoryProvider.overrideWithValue(playlists),
          isTrackFavoriteProvider(_track.id)
              .overrideWith((_) => Stream.value(true)),
        ],
        child: CupertinoApp(
          home: CupertinoPageScaffold(
            child: Consumer(
              builder: (context, ref, _) => Center(
                child: CupertinoButton(
                  onPressed: () => showTrackActionSheet(
                    context: context,
                    track: _track,
                    ref: ref,
                    trackContext: actionContext,
                  ),
                  child: const Text('Track actions'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Track actions'));
    await tester.pumpAndSettle();
  }

  testWidgets(
    'selection adds multiple songs through the existing playlist picker',
    (tester) async {
      final other = _track.copyWith(
        id: 'youtube_second',
        title: 'Another song',
        youtubeVideoId: 'abcdefghijk',
      );
      when(() => catalog.saveTracks([other, _track], preserveExisting: true))
          .thenAnswer((_) async {});
      when(() => playlists.addTracksToPlaylist('night', [other.id, _track.id]))
          .thenAnswer((_) async => const Success(null));

      var taps = 0;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            youtubeMusicRepositoryProvider.overrideWithValue(catalog),
            playlistsProvider.overrideWith((_) => Stream.value([playlist])),
            playlistTracksProvider('night')
                .overrideWith((_) => Stream.value([])),
            playlistRepositoryProvider.overrideWithValue(playlists),
          ],
          child: CupertinoApp(
            home: CupertinoPageScaffold(
              child: TrackSelectionScope(
                child: ListView(
                  children: [
                    for (final track in [_track, other])
                      SongRow(track: track, onTap: () => taps++),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.longPress(find.text(other.title));
      await tester.pumpAndSettle();
      await tester.tap(find.text(_track.title));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add to Playlist'));
      await tester.pumpAndSettle();
      expect(find.text('2 songs selected'), findsOneWidget);
      await tester.tap(find.text('Late Night'));
      await tester.pumpAndSettle();

      verify(
        () => playlists.addTracksToPlaylist('night', [other.id, _track.id]),
      ).called(1);
      expect(find.text('2 selected'), findsNothing);
      expect(taps, 0);
    },
  );

  testWidgets('Now Playing shows ListenBrainz stats for the selected track', (
    tester,
  ) async {
    await openMenu(tester);
    expect(find.text('YouTube Music'), findsOneWidget);
    expect(find.text('12 global listens'), findsOneWidget);
    expect(find.text('Favorited'), findsOneWidget);
    expect(find.text('Connect'), findsNothing);
    verify(() => listenBrainz.getStats(_query)).called(1);
  });

  testWidgets('Share Song sends the Musii Worker link to Android', (
    tester,
  ) async {
    final shares = <String>[];
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(songLinksPlatform, (call) async {
      expect(call.method, 'share');
      shares.add(call.arguments as String);
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(songLinksPlatform, null),
    );

    await openMenu(tester);
    await tester.ensureVisible(find.text('Share Song'));
    await tester.tap(find.text('Share Song'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Share Link'));
    await tester.pumpAndSettle();
    expect(shares, ['https://jam.blackpiratex.com/song/dQw4w9WgXcQ']);
  });

  testWidgets('Connect opens ListenBrainz settings from an album track', (
    tester,
  ) async {
    await openMenu(
      tester,
      account: null,
      actionContext: TrackActionContext.album,
    );
    await tester.tap(find.text('Connect'));
    await tester.pumpAndSettle();
    expect(find.byType(ListenBrainzSettingsPage), findsOneWidget);
    verifyNever(() => listenBrainz.getStats(_query));
  });

  testWidgets('the ListenBrainz row opens the matched track or its search', (
    tester,
  ) async {
    const channel = MethodChannel('plugins.flutter.io/url_launcher');
    final messenger = tester.binding.defaultBinaryMessenger;
    final opened = <String>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'launch');
      opened.add(call.arguments['url'] as String);
      return true;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

    await openMenu(tester);
    await tester.tap(find.text('ListenBrainz'));
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox());
    await openMenu(tester, account: null);
    await tester.tap(find.text('ListenBrainz'));
    await tester.pumpAndSettle();
    expect(opened.first, 'https://listenbrainz.org/track/${_stats.mbid}/');
    final search = Uri.parse(opened.last);
    expect(search.host, 'listenbrainz.org');
    expect(search.path, '/search/');
    expect(search.queryParameters, {
      'search_term': 'Floaters Jimmy Fontanez',
      'search_type': 'track',
    });
  });

  testWidgets('a temporary ListenBrainz lookup failure can be retried', (
    tester,
  ) async {
    var attempts = 0;
    when(() => listenBrainz.getStats(_query)).thenAnswer((_) async {
      if (++attempts == 1) throw const ListenBrainzApiFailure(503);
      return _stats;
    });

    await openMenu(tester);
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('12 global listens'), findsOneWidget);
    expect(attempts, 2);
  });

  testWidgets('playlist picker goes back and adds to the chosen playlist', (
    tester,
  ) async {
    when(() => playlists.addTrackToPlaylist('night', _track.id))
        .thenAnswer((_) async => const Success(null));

    await openMenu(tester);
    await tester.tap(find.text('Add to Playlist'));
    await tester.pumpAndSettle();
    expect(find.text('New Playlist'), findsOneWidget);
    expect(find.text('24 songs'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Play Next'), findsOneWidget);

    await tester.tap(find.text('Add to Playlist'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Late Night'));
    await tester.pumpAndSettle();
    verify(() => playlists.addTrackToPlaylist('night', _track.id)).called(1);
    expect(find.byType(TrackOverflowSheet), findsNothing);
  });

  testWidgets('New Playlist creates the playlist with the selected track', (
    tester,
  ) async {
    when(() => playlists.createPlaylist('Room', initialTrackId: _track.id))
        .thenAnswer((_) async => const Success('created'));

    await openMenu(tester);
    await tester.tap(find.text('Add to Playlist'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('New Playlist'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(CupertinoTextField), ' Room ');
    await tester.pump();
    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();
    verify(() => playlists.createPlaylist('Room', initialTrackId: _track.id))
        .called(1);
    expect(find.byType(TrackOverflowSheet), findsNothing);
  });

  for (final (label, kind, id, title) in [
    ('Go to Album', 'albums', 'MPREalbum', 'YouTube Audio Library'),
    ('Go to Artist', 'artists', 'UCartist', 'Jimmy Fontanez'),
  ]) {
    testWidgets('$label opens the linked YouTube Music collection', (
      tester,
    ) async {
      const channel = MethodChannel('test/track_collection_links');
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(channel, (call) async {
        expect(call.method, 'getTrackCollections');
        expect(call.arguments, {'videoId': _track.youtubeVideoId});
        return {
          'collections': [
            {'kind': kind, 'browseId': id, 'title': title},
          ],
        };
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      final album = (
        browseId: id,
        category: YouTubeMusicCategory.albums,
        title: title,
        subtitle: null,
        artworkUrl: null,
      );
      if (kind == 'albums') {
        when(() => catalog.browseAlbum(album)).thenAnswer(
          (_) async => (tracks: <Track>[], nextPage: null, header: null),
        );
      } else {
        when(() => listenBrainz.getStats(listenBrainzArtistQuery(title)))
            .thenAnswer((_) async => null);
        when(() => catalog.browseCollection(id)).thenAnswer(
          (_) async => (sections: <YouTubeMusicSection>[], nextPage: null),
        );
      }

      await openMenu(tester, client: const YouTubeMusicClient(channel));
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
      expect(find.byType(TrackOverflowSheet), findsNothing);
      expect(find.text(title), findsOneWidget);
      if (kind == 'albums') {
        verify(() => catalog.browseAlbum(album)).called(1);
      } else {
        verify(() => catalog.browseCollection(id)).called(1);
      }
    });
  }

  testWidgets('a missing catalog link opens the prefilled album search', (
    tester,
  ) async {
    const channel = MethodChannel('test/track_collection_fallback');
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (_) async => {});
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    const query = 'YouTube Audio Library Jimmy Fontanez';
    when(() => catalog.searchCollections(query, YouTubeMusicCategory.albums))
        .thenAnswer(
          (_) async =>
              (collections: <YouTubeMusicCollection>[], nextPage: null),
        );

    await openMenu(tester, client: const YouTubeMusicClient(channel));
    await tester.tap(find.text('Go to Album'));
    await tester.pumpAndSettle();
    expect(find.text('YouTube Music Albums'), findsOneWidget);
    expect(find.text(query), findsOneWidget);
    verify(() => catalog.searchCollections(query, YouTubeMusicCategory.albums))
        .called(1);
  });
}
