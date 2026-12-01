import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:musii/app/bootstrap/providers.dart';
import 'package:musii/core/error/failures.dart';
import 'package:musii/core/result/result.dart';
import 'package:musii/features/last_fm/domain/entities/last_fm_account.dart';
import 'package:musii/features/last_fm/domain/entities/scrobble_settings.dart';
import 'package:musii/features/last_fm/domain/repositories/last_fm_repository.dart';
import 'package:musii/features/last_fm/presentation/pages/last_fm_settings_page.dart';
import 'package:musii/features/last_fm/presentation/providers/last_fm_providers.dart';
import 'package:musii/features/library/domain/entities/music_entities.dart';
import 'package:musii/features/library/presentation/widgets/track_overflow_sheet.dart';
import 'package:musii/features/playlists/domain/entities/playlist.dart';
import 'package:musii/features/playlists/domain/repositories/playlist_repository.dart';
import 'package:musii/features/youtube_music/data/youtube_music_client.dart';
import 'package:musii/features/youtube_music/data/youtube_music_repository.dart';
import 'package:musii/features/youtube_music/domain/youtube_music_collection.dart';

class _LastFm extends Mock implements LastFmRepository {}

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
const _account = LastFmAccount(username: 'listener', profileUrl: '');

void main() {
  late _LastFm lastFm;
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
    lastFm = _LastFm();
    playlists = _Playlists();
    catalog = _Catalog();
    when(() => lastFm.getApiKey()).thenAnswer((_) async => null);
    when(
      () => lastFm.getTrackScrobbleCount(
        username: 'listener',
        artist: 'Jimmy Fontanez',
        title: 'Floaters',
      ),
    ).thenAnswer((_) async => const Success(12));
  });

  Future<void> openMenu(
    WidgetTester tester, {
    LastFmAccount? account = _account,
    YouTubeMusicClient client = const YouTubeMusicClient(),
  }) async {
    await tester.binding.setSurfaceSize(const Size(400, 840));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          youtubeMusicClientProvider.overrideWithValue(client),
          youtubeMusicRepositoryProvider.overrideWithValue(catalog),
          lastFmRepositoryProvider.overrideWithValue(lastFm),
          lastFmAccountProvider.overrideWith((_) => Stream.value(account)),
          isAlbumFavoriteProvider.overrideWith((_, _) => Stream.value(false)),
          lastFmSettingsProvider.overrideWith(
            (_) => Stream.value(const ScrobbleSettings()),
          ),
          lastFmPendingScrobblesProvider.overrideWith((_) => Stream.value([])),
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
                    trackContext: TrackActionContext.nowPlaying,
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

  testWidgets('summary uses the connected account and the selected track', (
    tester,
  ) async {
    await openMenu(tester);
    expect(find.text('YouTube Music'), findsOneWidget);
    expect(find.text('12 scrobbles'), findsOneWidget);
    expect(find.text('Favorited'), findsOneWidget);
    expect(find.text('Connect'), findsNothing);
    verify(
      () => lastFm.getTrackScrobbleCount(
        username: 'listener',
        artist: 'Jimmy Fontanez',
        title: 'Floaters',
      ),
    ).called(1);
  });

  testWidgets('Connect opens existing Last.fm settings', (tester) async {
    await openMenu(tester, account: null);
    await tester.tap(find.text('Connect'));
    await tester.pumpAndSettle();
    expect(find.byType(LastFmSettingsPage), findsOneWidget);
    verifyNever(
      () => lastFm.getTrackScrobbleCount(
        username: any(named: 'username'),
        artist: any(named: 'artist'),
        title: any(named: 'title'),
      ),
    );
  });

  testWidgets('scrobbling-only keys can open the account track history', (
    tester,
  ) async {
    when(
      () => lastFm.getTrackScrobbleCount(
        username: 'listener',
        artist: 'Jimmy Fontanez',
        title: 'Floaters',
      ),
    ).thenAnswer(
      (_) async => const Failure(
        LastFmApiFailure('Last.fm Pro required', errorCode: 33),
      ),
    );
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
    expect(find.text('API key needs Pro'), findsOneWidget);
    expect(find.text('Connect'), findsNothing);
    await tester.tap(find.text('View on Last.fm'));
    await tester.pumpAndSettle();
    expect(opened, [
      'https://www.last.fm/user/listener/library/music/Jimmy%20Fontanez/_/Floaters',
    ]);
  });

  testWidgets('a temporary Last.fm read failure can be retried', (
    tester,
  ) async {
    var attempts = 0;
    when(
      () => lastFm.getTrackScrobbleCount(
        username: 'listener',
        artist: 'Jimmy Fontanez',
        title: 'Floaters',
      ),
    ).thenAnswer(
      (_) async => ++attempts == 1
          ? const Failure(LastFmNetworkFailure('Timed out'))
          : const Success(12),
    );

    await openMenu(tester);
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('12 scrobbles'), findsOneWidget);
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
