import 'dart:async';
import 'dart:ui' show Tristate;

import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mocktail/mocktail.dart';
import 'package:musii/app/bootstrap/providers.dart';
import 'package:musii/features/listenbrainz/data/listenbrainz_api.dart';
import 'package:musii/features/listenbrainz/presentation/listenbrainz_providers.dart';
import 'package:musii/app/router/app_router.dart';
import 'package:musii/app/theme/app_theme.dart';
import 'package:musii/core/error/failures.dart';
import 'package:musii/features/authentication/domain/entities/auth_user.dart';
import 'package:musii/features/cache/presentation/collection_downloads.dart';
import 'package:musii/features/favorites/domain/album_favorite.dart';
import 'package:musii/features/library/domain/entities/music_entities.dart';
import 'package:musii/features/library/domain/entities/sync_progress.dart';
import 'package:musii/features/library/presentation/pages/album_detail_page.dart';
import 'package:musii/features/library/presentation/pages/artist_detail_page.dart';
import 'package:musii/features/library/presentation/widgets/album_detail_view.dart';
import 'package:musii/features/library/presentation/widgets/artist_detail_view.dart';
import 'package:musii/features/library/presentation/widgets/library_surfaces.dart';
import 'package:musii/features/playback/domain/entities/playback_repository.dart';
import 'package:musii/features/playback/domain/entities/playback_state.dart';
import 'package:musii/features/playback/presentation/widgets/mini_player.dart';
import 'package:musii/features/playlists/domain/entities/playlist.dart';
import 'package:musii/features/playlists/presentation/pages/playlist_detail_page.dart';
import 'package:musii/features/search/presentation/pages/search_page.dart';
import 'package:musii/features/youtube_music/data/youtube_music_client.dart';
import 'package:musii/features/youtube_music/data/youtube_music_repository.dart';
import 'package:musii/features/youtube_music/domain/youtube_music_account.dart';
import 'package:musii/features/youtube_music/domain/youtube_music_collection.dart';

class _Catalog extends Mock implements YouTubeMusicRepository {}

class _Playback extends Mock implements PlaybackRepository {}

class _Account extends YouTubeMusicAccountNotifier {
  _Account(this._initial);
  final YouTubeMusicAccount? _initial;

  @override
  Future<YouTubeMusicAccount?> build() async => _initial;

  void change(YouTubeMusicAccount? account) => state = AsyncData(account);
}

const _owner = YouTubeMusicAccount('Listener');
const _driveSong = Track(
  id: 'drive_song',
  driveFileId: 'drive_song',
  sourceId: 'source_gdrive_fixture',
  title: 'Same Song',
  normalizedTitle: 'same song',
  artistName: 'Artist A',
  albumId: 'shared',
  albumName: 'Shared Album',
);
const _youtubeSong = Track(
  id: 'youtube_YTMfixture1',
  youtubeVideoId: 'YTMfixture1',
  sourceId: 'source_youtube_music',
  title: 'Same Song',
  normalizedTitle: 'same song',
  artistName: 'Artist A',
  albumName: 'Shared Album',
);
const _otherSong = Track(
  id: 'drive_other',
  driveFileId: 'drive_other',
  sourceId: 'source_gdrive_fixture',
  title: 'Another Song',
  normalizedTitle: 'another song',
  artistName: 'Artist B',
);
const _driveAlbum = Album(
  id: 'shared',
  title: 'Shared Album',
  normalizedTitle: 'shared album',
  artistName: 'Artist A',
);
const YouTubeMusicCollection _youtubeAlbum = (
  browseId: 'shared',
  category: YouTubeMusicCategory.albums,
  title: 'Shared Album',
  subtitle: 'Artist A',
  artworkUrl: null,
);

YouTubeMusicBrowsePage _page({
  List<Track> songs = const [],
  List<YouTubeMusicCollection> collections = const [],
  String? nextPage,
}) => (
  sections: [(title: '', tracks: songs, collections: collections)],
  nextPage: nextPage,
);

Finder _chip(String label) => find.descendant(
  of: find.byType(LibrarySourceChips),
  matching: find.text(label),
);

Finder _song(String key) => find.byKey(ValueKey(key));

Finder _tab(String label) => find.descendant(
  of: find.byType(CupertinoTabBar),
  matching: find.text(label),
);

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  late _Catalog catalog;
  late _Playback playback;
  late _Account session;

  setUpAll(() {
    registerFallbackValue(_owner);
    registerFallbackValue(_driveSong);
    registerFallbackValue(YouTubeMusicCategory.songs);
  });

  setUp(() {
    catalog = _Catalog();
    playback = _Playback();
    when(
      () =>
          catalog.browseLibrary(any(), any(), nextPage: any(named: 'nextPage')),
    ).thenAnswer((_) async => _page());
    when(() => catalog.saveTracks(any())).thenAnswer((_) async {});
    const YouTubeMusicDiscoveryPage empty = (shelves: [], nextPage: null);
    for (final feed in YouTubeDiscoveryFeed.values) {
      when(() => catalog.browseHome(feed, any()))
          .thenAnswer((_) async => empty);
    }
    when(() => catalog.browseMixes(any())).thenAnswer((_) async => _page());
    when(
      () => playback.playCollection(
        any(),
        startIndex: any(named: 'startIndex'),
        shuffle: any(named: 'shuffle'),
      ),
    ).thenAnswer((_) async {});
    when(
      () => playback.playTrack(
        any(),
        queue: any(named: 'queue'),
        queueIndex: any(named: 'queueIndex'),
      ),
    ).thenAnswer((_) async {});
  });

  Future<void> mount(
    WidgetTester tester, {
    String location = '/library',
    List<Track> driveTracks = const [_driveSong, _otherSong],
    List<Album> driveAlbums = const [_driveAlbum],
    List<Track> favorites = const [],
    List<DownloadedCollection> downloads = const [],
    YouTubeMusicAccount? account = _owner,
    PlayerStateSnapshot player = const PlayerStateSnapshot(),
    Size size = const Size(400, 865),
    double textScale = 1,
    bool light = false,
    ArtistWithAlbums? artistDetail,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.view.padding = const FakeViewPadding(top: 28, bottom: 20);
    tester.view.viewPadding = const FakeViewPadding(top: 28, bottom: 20);
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    session = _Account(account);
    final playlists = [
      Playlist(
        id: 'local_list',
        name: 'Local Playlist',
        createdAt: DateTime(2026),
        updatedAt: DateTime(2026),
      ),
    ];
    appRouter.go(location);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          listenBrainzAccountProvider.overrideWith((ref) => Stream.value(null)),
          isAlbumFavoriteProvider.overrideWith((_, _) => Stream.value(false)),
          listenBrainzStatsProvider.overrideWith(
            (_, query) async =>
                query ==
                    listenBrainzArtistQuery(artistDetail?.artist.name ?? '')
                ? (
                    mbid: 'b1392450-e666-3926-a536-22c65f834433',
                    listens: 86,
                    listeners: 24,
                  )
                : null,
          ),
          youtubeMusicAccountProvider.overrideWith(() => session),
          youtubeMusicRepositoryProvider.overrideWithValue(catalog),
          playbackRepositoryProvider.overrideWithValue(playback),
          playerStateProvider.overrideWith((_) => Stream.value(player)),
          currentUserProvider.overrideWith(
            (_) => Stream.value(
              const AuthUser(id: 'drive', email: 'drive@example.com'),
            ),
          ),
          playbackHistoryProvider.overrideWith((_) => Stream.value([])),
          favoriteTracksProvider.overrideWith((_) => Stream.value(favorites)),
          downloadedCollectionsProvider.overrideWith((_) async => downloads),
          allTracksProvider('recent')
              .overrideWith((_) => Stream.value(driveTracks)),
          allTracksProvider(null)
              .overrideWith((_) => Stream.value(driveTracks)),
          allAlbumsProvider.overrideWith((_) => Stream.value(driveAlbums)),
          allArtistsProvider.overrideWith(
            (_) => Stream.value(const [
              Artist(
                id: 'drive_artist',
                name: 'Drive Artist',
                normalizedName: 'drive artist',
                artworkPath: '/tmp/artist_fixture.png',
              ),
            ]),
          ),
          playlistsProvider.overrideWith((_) => Stream.value(playlists)),
          playlistTracksProvider('local_list')
              .overrideWith((_) => Stream.value([])),
          if (artistDetail != null) ...[
            artistDetailProvider(artistDetail.artist.id)
                .overrideWith((_) => Stream.value(artistDetail)),
            artistPlaylistsProvider(artistDetail.artist.id)
                .overrideWith((_) => Stream.value(playlists)),
            playlistEntriesProvider('local_list')
                .overrideWith((_) => Stream.value([])),
          ],
          drivePlaylistsProvider.overrideWith((_) => Stream.value([])),
          syncProgressProvider.overrideWith(
            (_) => Stream.value(const SyncProgress()),
          ),
          savedMusicSourceProvider.overrideWith((_) async => null),
          albumDetailProvider(_driveAlbum.id).overrideWith(
            (_) => Stream.value(
              const AlbumWithTracks(album: _driveAlbum, tracks: []),
            ),
          ),
          isTrackFavoriteProvider.overrideWith((_, _) => Stream.value(false)),
        ],
        child: CupertinoApp.router(
          routerConfig: appRouter,
          theme: light ? AppTheme.lightTheme : AppTheme.darkTheme,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('system Back returns to Home and asks before exiting', (
    tester,
  ) async {
    var exits = 0;
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'SystemNavigator.pop') exits++;
      return null;
    });
    addTearDown(() {
      messenger.setMockMethodCallHandler(SystemChannels.platform, null);
    });
    await mount(tester, location: '/library/songs');

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(appRouter.state.uri.path, '/library');

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(appRouter.state.uri.path, '/home');
    expect(find.text('Exit Musii?'), findsNothing);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Exit Musii?'), findsOneWidget);
    await _tap(tester, find.text('Cancel'));
    expect(exits, 0);
    expect(find.text('Exit Musii?'), findsNothing);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await _tap(tester, find.text('Exit'));
    expect(exits, 1);
  });

  testWidgets('downloaded albums open from Library using local tracks', (
    tester,
  ) async {
    final downloaded = _youtubeSong.copyWith(
      isPinnedOffline: true,
      isCached: true,
    );
    final collection = DownloadCollection.album((
      identity: (source: AlbumSource.youtube, id: 'saved_album'),
      browseId: 'saved_album',
      title: 'Offline Release',
      artist: 'Test Artist',
      year: null,
      artworkPath: null,
      artworkUrl: null,
    ));
    await mount(
      tester,
      account: null,
      driveTracks: [downloaded, _driveSong],
      downloads: [
        (collection: collection, trackIds: [downloaded.id, _driveSong.id]),
      ],
    );

    await _tap(tester, find.text('Downloads'));
    final card = find.text(collection.title);
    await tester.ensureVisible(card);
    await _tap(tester, card);

    final album = tester.widget<AlbumDetailView>(find.byType(AlbumDetailView));
    expect(album.album.title, collection.title);
    expect(album.tracks.map((track) => track.id), [downloaded.id]);
    await _tap(tester, find.text('Play').first);
    verify(
      () =>
          playback.playCollection([downloaded], startIndex: 0, shuffle: false),
    ).called(1);
  });

  testWidgets('Library Favorites shows local favorites across sources', (
    tester,
  ) async {
    await mount(tester, account: null, favorites: [_driveSong, _youtubeSong]);
    await _tap(tester, find.text('Favorites'));
    expect(_song('drive:drive_song'), findsOneWidget);
    expect(_song('youtube:YTMfixture1'), findsOneWidget);
    expect(_song('drive:drive_other'), findsNothing);

    await _tap(tester, _chip('YouTube Music'));
    expect(_song('drive:drive_song'), findsNothing);
    await _tap(tester, _song('youtube:YTMfixture1'));
    verify(
      () => playback.playCollection(
        [_youtubeSong],
        startIndex: 0,
        shuffle: false,
      ),
    ).called(1);
    verifyNever(() => catalog.browseLibrary(any(), any()));
  });

  testWidgets('Downloads opens pinned YouTube songs while signed out', (
    tester,
  ) async {
    final downloaded = _youtubeSong.copyWith(
      isPinnedOffline: true,
      isCached: true,
    );
    await mount(tester, account: null, driveTracks: [_driveSong, downloaded]);
    await _tap(tester, find.text('Downloads'));
    expect(find.text('Downloads (1)'), findsOneWidget);
    expect(_song('youtube:YTMfixture1'), findsOneWidget);
    expect(_song('drive:drive_song'), findsNothing);

    await _tap(tester, _song('youtube:YTMfixture1'));
    verify(
      () =>
          playback.playCollection([downloaded], startIndex: 0, shuffle: false),
    ).called(1);
    verifyNever(() => catalog.browseLibrary(any(), any()));
  });

  testWidgets(
    'artist page keeps the full queue, related releases and play routes',
    (tester) async {
      final tracks = [
        for (var index = 1; index <= 4; index++)
          _driveSong.copyWith(
            id: 'artist_song_$index',
            title: 'Harbor Song $index',
            albumName: 'Shared Album',
            durationMs: 222000,
          ),
      ];
      await mount(
        tester,
        location: '/library/artist/drive_artist',
        player: PlayerStateSnapshot(currentTrack: tracks[1]),
        artistDetail: ArtistWithAlbums(
          artist: const Artist(
            id: 'drive_artist',
            name: 'Blue Harbor',
            normalizedName: 'blue harbor',
            artworkPath: '/tmp/artist_fixture.png',
          ),
          albums: const [_driveAlbum],
          appearances: const [
            Album(
              id: 'guest',
              title: 'Guest Release',
              normalizedTitle: 'guest release',
            ),
          ],
          topTracks: tracks,
        ),
      );
      expect(find.text('Blue Harbor'), findsOneWidget);
      expect(find.text('4 songs · 1 album'), findsOneWidget);
      expect(find.text('ListenBrainz · 86 global listens'), findsOneWidget);
      expect(find.text('3:42'), findsNWidgets(3));
      expect(find.text('Harbor Song 4'), findsNothing);
      expect(
        find.bySemanticsLabel('More options for Harbor Song 1'),
        findsOneWidget,
      );
      expect(find.byType(MiniPlayer), findsOneWidget);
      expect(find.byType(CupertinoTabBar), findsOneWidget);
      await _tap(
        tester,
        find.bySemanticsLabel('More options for Harbor Song 1'),
      );
      expect(find.text('Play Next'), findsOneWidget);
      expect(find.text('Add to Playlist'), findsOneWidget);
      await _tap(tester, find.bySemanticsLabel('Close'));
      await _tap(tester, find.widgetWithText(CupertinoButton, 'Shuffle'));
      verify(
        () => playback.playCollection(tracks, startIndex: 0, shuffle: true),
      ).called(1);
      await _tap(tester, find.byKey(const ValueKey('artist_song_2')));
      verify(() => playback.playTrack(tracks[1], queue: tracks, queueIndex: 1))
          .called(1);
      await _tap(tester, find.text('See All'));
      expect(find.byType(ArtistSongsPage), findsOneWidget);
      await _tap(tester, find.text('Harbor Song 4'));
      verify(() => playback.playTrack(tracks[3], queue: tracks, queueIndex: 3))
          .called(1);
      appRouter.pop();
      await tester.pumpAndSettle();

      final scrollable = find
          .descendant(
            of: find.byType(ArtistDetailView),
            matching: find.byType(Scrollable),
          )
          .first;
      await tester.scrollUntilVisible(
        find.text('Guest Release'),
        160,
        scrollable: scrollable,
      );
      expect(find.text('Appears On'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Local Playlist'),
        160,
        scrollable: scrollable,
      );
      await _tap(tester, find.text('Local Playlist'));
      expect(
        tester
            .widget<PlaylistDetailPage>(find.byType(PlaylistDetailPage))
            .playlistId,
        'local_list',
      );
      appRouter.pop();
      tester.view.physicalSize = const Size(320, 620);
      tester.platformDispatcher.textScaleFactorTestValue = 1.7;
      await tester.pumpAndSettle();
      tester.state<ScrollableState>(scrollable).position.jumpTo(0);
      await tester.pumpAndSettle();
      final shuffle = find.widgetWithText(CupertinoButton, 'Shuffle');
      await tester.ensureVisible(shuffle);
      await tester.pumpAndSettle();
      await _tap(tester, shuffle);
      verify(
        () => playback.playCollection(tracks, startIndex: 0, shuffle: true),
      ).called(1);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'category inherits selection and keeps local filters on branch changes',
    (tester) async {
      final semantics = tester.ensureSemantics();
      final recent = _driveSong.copyWith(addedAt: DateTime(2026, 11, 1));
      await mount(
        tester,
        size: const Size(400, 560),
        driveTracks: [recent, _otherSong],
      );

      expect(
        tester.getSemantics(_chip('All Music')).flagsCollection.isSelected,
        Tristate.isTrue,
      );
      await _tap(tester, _chip('Google Drive'));
      expect(find.text('Recently Added'), findsOneWidget);
      expect(find.text('See All'), findsNothing);
      final landingScroll = tester
          .widget<LibraryScaffold>(find.byType(LibraryScaffold))
          .controller;
      // Keep an offset that still leaves the category visible.
      landingScroll.jumpTo(14);
      await tester.pump();
      await _tap(tester, find.text('Songs'));
      expect(
        tester.getSemantics(_chip('Google Drive')).flagsCollection.isSelected,
        Tristate.isTrue,
      );
      expect(
        tester
            .widget<CupertinoTabBar>(find.byType(CupertinoTabBar))
            .currentIndex,
        1,
      );
      await tester.enterText(find.byType(CupertinoTextField), 'Artist B');
      await tester.pumpAndSettle();
      expect(find.text('Another Song'), findsOneWidget);
      await _tap(tester, _chip('All Music'));

      await _tap(tester, _tab('Home'));
      await _tap(tester, _tab('Library'));
      expect(
        tester
            .widget<CupertinoTextField>(find.byType(CupertinoTextField))
            .controller
            ?.text,
        'Artist B',
      );
      expect(
        tester.getSemantics(_chip('All Music')).flagsCollection.isSelected,
        Tristate.isTrue,
      );
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(
        tester.getSemantics(_chip('Google Drive')).flagsCollection.isSelected,
        Tristate.isTrue,
      );
      expect(landingScroll.offset, 14);

      await _tap(tester, find.text('Albums'));
      await _tap(tester, find.widgetWithText(CupertinoButton, 'Library'));
      expect(
        tester.getSemantics(_chip('Google Drive')).flagsCollection.isSelected,
        Tristate.isTrue,
      );
      semantics.dispose();
    },
  );

  testWidgets('Library opens the unified Search tab', (tester) async {
    await mount(tester, location: '/search');
    await _tap(tester, _tab('Library'));
    await _tap(tester, find.bySemanticsLabel('Search Music'));
    expect(find.byType(SearchPage), findsOneWidget);
    expect(find.byType(CupertinoSearchTextField), findsOneWidget);
  });

  testWidgets(
    'merged Songs retain canonical identity and snapshot the visible queue',
    (tester) async {
      final next = _youtubeSong.copyWith(
        id: 'youtube_YTMfixture2',
        youtubeVideoId: 'YTMfixture2',
        title: 'Newest Song',
      );
      when(() => catalog.browseLibrary(_owner, YouTubeMusicCategory.songs))
          .thenAnswer(
            (_) async =>
                _page(songs: [_youtubeSong, _youtubeSong], nextPage: 'next'),
          );
      when(
        () => catalog.browseLibrary(
          _owner,
          YouTubeMusicCategory.songs,
          nextPage: 'next',
        ),
      ).thenAnswer(
        (_) async => _page(songs: [_youtubeSong, next], nextPage: 'next'),
      );
      await mount(
        tester,
        location: '/library/songs',
        player: PlayerStateSnapshot(
          currentTrack: _youtubeSong.copyWith(id: 'elsewhere'),
        ),
      );

      final drive = _song('drive:${_driveSong.id}');
      final youtube = _song('youtube:${_youtubeSong.youtubeVideoId}');
      expect(drive, findsOneWidget);
      expect(youtube, findsOneWidget);
      expect(
        find.text('Same Song'),
        findsNWidgets(3),
      ); // Two rows plus mini-player.
      expect(
        tester
            .widget<Text>(
              find.descendant(of: youtube, matching: find.text('Same Song')),
            )
            .style
            ?.color,
        isNot(
          tester
              .widget<Text>(
                find.descendant(of: drive, matching: find.text('Same Song')),
              )
              .style
              ?.color,
        ),
      );
      await _tap(tester, find.text('Load more'));
      expect(
        find.text('Load more'),
        findsNothing,
      ); // Repeated token was exhausted.
      await _tap(tester, find.text('Title'));
      await _tap(tester, find.text('Title (Z–A)'));
      await tester.enterText(find.byType(CupertinoTextField), 'Shared Album');
      await tester.pumpAndSettle();
      expect(find.text('Another Song'), findsNothing);
      expect(
        tester.getTopLeft(drive).dy,
        lessThan(tester.getTopLeft(youtube).dy),
      );

      final saved = Completer<void>();
      when(() => catalog.saveTracks(any())).thenAnswer((_) => saved.future);
      await tester.tap(find.widgetWithText(CupertinoButton, 'Shuffle'));
      await tester.pump();
      await _tap(tester, _chip('Google Drive'));
      saved.complete();
      await tester.pumpAndSettle();
      final tracks =
          verify(
                () => playback.playCollection(
                  captureAny(),
                  startIndex: 0,
                  shuffle: true,
                ),
              ).captured.single
              as List<Track>;
      expect(tracks, [_driveSong, _youtubeSong, next]);
      expect(() => tracks.add(_otherSong), throwsUnsupportedError);

      await _tap(tester, _chip('All Music'));
      await _tap(tester, find.text('Load more'));
      await _tap(
        tester,
        find.descendant(of: youtube, matching: find.text('Same Song')),
      );
      verify(
        () => playback.playCollection(
          [_driveSong, _youtubeSong, next],
          startIndex: 1,
          shuffle: false,
        ),
      ).called(1);
      await _tap(tester, find.widgetWithText(CupertinoButton, 'Play'));
      verify(
        () => playback.playCollection(
          [_driveSong, _youtubeSong, next],
          startIndex: 0,
          shuffle: false,
        ),
      ).called(1);

      await _tap(
        tester,
        find.bySemanticsLabel('More actions for Same Song').last,
      );
      expect(find.text('Download for Offline'), findsOneWidget);
      expect(find.text('Add to Playlist'), findsOneWidget);
      await _tap(tester, find.bySemanticsLabel('Close'));
      await tester.longPress(
        find.descendant(of: drive, matching: find.text('Same Song')),
      );
      await tester.pumpAndSettle();
      expect(find.text('1 selected'), findsOneWidget);
      expect(find.text('Download for Offline'), findsNothing);
      expect(find.text('Add to Playlist'), findsOneWidget);
      expect(find.text('Play Next'), findsOneWidget);
      expect(find.text('Add to Queue'), findsOneWidget);
    },
  );

  testWidgets(
    'partial failure and failed continuation keep the remaining source usable',
    (tester) async {
      var initialCalls = 0;
      var continuationCalls = 0;
      when(
        () => catalog.browseLibrary(_owner, YouTubeMusicCategory.songs),
      ).thenAnswer((_) async {
        if (++initialCalls == 1) throw const NetworkFailure('You are offline.');
        return _page(songs: [_youtubeSong], nextPage: 'next');
      });
      final result = _youtubeSong.copyWith(
        id: 'youtube_Found123456',
        youtubeVideoId: 'Found123456',
        title: 'Hidden Result',
      );
      when(
        () => catalog.browseLibrary(
          _owner,
          YouTubeMusicCategory.songs,
          nextPage: 'next',
        ),
      ).thenAnswer((_) async {
        if (++continuationCalls == 1) throw const NetworkFailure('Try again.');
        return _page(songs: [result]);
      });
      await mount(tester, location: '/library/songs');
      expect(find.text('Another Song'), findsOneWidget);
      expect(find.textContaining('offline'), findsOneWidget);
      await _tap(tester, find.widgetWithText(CupertinoButton, 'Play'));
      verify(
        () => playback.playCollection(
          [_otherSong, _driveSong],
          startIndex: 0,
          shuffle: false,
        ),
      ).called(1);
      await _tap(tester, find.text('Retry'));
      await tester.enterText(find.byType(CupertinoTextField), 'Hidden');
      await tester.pumpAndSettle();
      expect(
        find.text('Searching loaded YouTube Music results.'),
        findsOneWidget,
      );
      expect(find.textContaining('No matching songs'), findsOneWidget);
      await _tap(tester, find.text('Load more'));
      expect(continuationCalls, 1);
      await _tap(tester, find.text('Retry'));
      expect(continuationCalls, 2);
      expect(find.text('Hidden Result'), findsOneWidget);
      expect(find.textContaining('No matching songs'), findsNothing);
    },
  );

  testWidgets(
    'account replacement discards old private rows and in-flight continuation',
    (tester) async {
      final replacement = YouTubeMusicAccount(_owner.name);
      final oldContinuation = Completer<YouTubeMusicBrowsePage>();
      final newSong = _youtubeSong.copyWith(
        id: 'youtube_newAccount1',
        youtubeVideoId: 'newAccount1',
        title: 'New Account Song',
      );
      when(
        () => catalog.browseLibrary(_owner, YouTubeMusicCategory.songs),
      ).thenAnswer((_) async => _page(songs: [_youtubeSong], nextPage: 'old'));
      when(
        () => catalog.browseLibrary(
          _owner,
          YouTubeMusicCategory.songs,
          nextPage: 'old',
        ),
      ).thenAnswer((_) => oldContinuation.future);
      when(() => catalog.browseLibrary(replacement, YouTubeMusicCategory.songs))
          .thenAnswer((_) async => _page(songs: [newSong]));
      await mount(tester, location: '/library/songs');
      await tester.tap(find.text('Load more'));
      await tester.pump();
      session.change(replacement);
      await tester.pumpAndSettle();
      expect(_song('youtube:${_youtubeSong.youtubeVideoId}'), findsNothing);
      expect(find.text('New Account Song'), findsOneWidget);
      expect(find.text('Another Song'), findsOneWidget);

      oldContinuation.complete(
        _page(songs: [_youtubeSong.copyWith(title: 'Old Private Song')]),
      );
      await tester.pumpAndSettle();
      expect(find.text('Old Private Song'), findsNothing);
      expect(find.text('Load more'), findsNothing);
      session.change(null);
      await tester.pumpAndSettle();
      expect(find.text('New Account Song'), findsNothing);
      expect(find.text('Sign in to YouTube Music'), findsOneWidget);
    },
  );

  testWidgets('expired YouTube Music session offers reconnect', (tester) async {
    when(() => catalog.browseLibrary(_owner, YouTubeMusicCategory.albums))
        .thenThrow(const AuthenticationFailure('Session expired.'));
    await mount(tester, location: '/library/albums?source=youtube');
    expect(find.text('Reconnect YouTube Music'), findsOneWidget);
    expect(find.text('Retry'), findsNothing);
    expect(find.byType(LibraryAlbumCard), findsNothing);

    final reconnected = YouTubeMusicAccount(_owner.name);
    when(() => catalog.browseLibrary(reconnected, YouTubeMusicCategory.albums))
        .thenAnswer((_) async => _page(collections: [_youtubeAlbum]));
    session.change(reconnected);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('youtube:shared')), findsOneWidget);
    expect(find.text('Reconnect YouTube Music'), findsNothing);
  });

  testWidgets(
    'Albums grid separates provider identities and opens the correct details',
    (tester) async {
      const second = (
        browseId: 'remote_next',
        category: YouTubeMusicCategory.albums,
        title: 'Remote Encore',
        subtitle: 'Artist B',
        artworkUrl: null,
      );
      when(() => catalog.browseLibrary(_owner, YouTubeMusicCategory.albums))
          .thenAnswer(
            (_) async => _page(
              collections: [_youtubeAlbum, _youtubeAlbum],
              nextPage: 'albums',
            ),
          );
      when(
        () => catalog.browseLibrary(
          _owner,
          YouTubeMusicCategory.albums,
          nextPage: 'albums',
        ),
      ).thenAnswer((_) async => _page(collections: [second]));
      when(() => catalog.browseAlbum(_youtubeAlbum, account: _owner))
          .thenAnswer(
            (_) async => (tracks: [_youtubeSong], nextPage: null, header: null),
          );

      await mount(tester, location: '/library/albums');
      final drive = find.byKey(const ValueKey('drive:shared'));
      final youtube = find.byKey(const ValueKey('youtube:shared'));
      expect(drive, findsOneWidget);
      expect(youtube, findsOneWidget);
      expect(tester.getTopLeft(drive).dy, tester.getTopLeft(youtube).dy);
      expect(
        tester.getTopLeft(drive).dx,
        lessThan(tester.getTopLeft(youtube).dx),
      );
      await tester.enterText(find.byType(CupertinoTextField), 'Artist A');
      await tester.pumpAndSettle();
      await _tap(tester, drive);
      expect(
        tester.widget<AlbumDetailPage>(find.byType(AlbumDetailPage)).albumId,
        _driveAlbum.id,
      );
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<CupertinoTextField>(find.byType(CupertinoTextField))
            .controller
            ?.text,
        'Artist A',
      );
      await _tap(tester, youtube);
      verify(() => catalog.browseAlbum(_youtubeAlbum, account: _owner))
          .called(1);
      expect(find.text('Shared Album'), findsWidgets);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await _tap(tester, _chip('YouTube Music'));
      await tester.enterText(find.byType(CupertinoTextField), 'Artist B');
      await tester.pumpAndSettle();
      expect(youtube, findsNothing);
      await _tap(tester, find.text('Load more'));
      expect(find.text('Remote Encore'), findsOneWidget);
      expect(find.widgetWithText(CupertinoButton, 'Shuffle'), findsNothing);
    },
  );

  testWidgets(
    'Recently Added See All opens the complete newest-first Drive grid',
    (tester) async {
      final albums = [
        for (var index = 0; index < 10; index++)
          Album(
            id: 'album-$index',
            title: 'Collection $index',
            normalizedTitle: 'collection $index',
          ),
      ];
      final tracks = [
        for (final (index, album) in albums.indexed)
          _driveSong.copyWith(
            id: 'song-$index',
            albumId: album.id,
            addedAt: DateTime(2026, 11, index + 1),
          ),
      ];
      await mount(
        tester,
        driveTracks: tracks,
        driveAlbums: albums,
        account: null,
      );
      expect(find.text('Collection 9'), findsOneWidget);
      expect(find.text('Collection 8'), findsOneWidget);
      await _tap(tester, find.text('See All'));
      expect(find.text('Search albums'), findsOneWidget);
      expect(find.text('Collection 9'), findsOneWidget);
      expect(find.text('Collection 8'), findsOneWidget);
      final scroll = find.byType(CustomScrollView);
      await tester.scrollUntilVisible(
        find.text('Collection 0'),
        300,
        scrollable: find
            .descendant(of: scroll, matching: find.byType(Scrollable))
            .first,
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Collection 0'));
      await tester.pumpAndSettle();
      expect(find.text('Collection 0').hitTestable(), findsOneWidget);
    },
  );

  testWidgets(
    'Artists and Playlists keep their source groups and entry points',
    (tester) async {
      const artist = (
        browseId: 'remote_artist',
        category: YouTubeMusicCategory.artists,
        title: 'Remote Artist',
        subtitle: null,
        artworkUrl: null,
      );
      const playlist = (
        browseId: 'remote_playlist',
        category: YouTubeMusicCategory.playlists,
        title: 'Remote Playlist',
        subtitle: null,
        artworkUrl: null,
      );
      when(() => catalog.browseLibrary(_owner, YouTubeMusicCategory.artists))
          .thenAnswer((_) async => _page(collections: [artist]));
      when(() => catalog.browseLibrary(_owner, YouTubeMusicCategory.playlists))
          .thenAnswer((_) async => _page(collections: [playlist]));
      await mount(tester);
      await _tap(tester, find.text('Artists'));
      expect(find.text('Google Drive'), findsOneWidget);
      expect(find.text('Drive Artist'), findsOneWidget);
      expect(find.text('Remote Artist'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await _tap(tester, find.text('Playlists'));
      expect(find.text('Musii Playlists'), findsOneWidget);
      expect(find.text('Local Playlist'), findsOneWidget);
      expect(find.text('Remote Playlist'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await _tap(tester, _chip('YouTube Music'));
      await _tap(tester, find.text('Playlists'));
      expect(find.text('Remote Playlist'), findsOneWidget);
      expect(find.text('Local Playlist'), findsNothing);
    },
  );

  testWidgets('large-text compact layout scrolls above the dock and keyboard', (
    tester,
  ) async {
    final tracks = [
      for (var index = 0; index < 12; index++)
        _driveSong.copyWith(
          id: 'track-$index',
          title: 'Song ${index.toString().padLeft(2, '0')}',
        ),
    ];
    await mount(
      tester,
      location: '/library/songs?source=drive',
      size: const Size(320, 700),
      textScale: 2,
      light: true,
      driveTracks: tracks,
      player: const PlayerStateSnapshot(currentTrack: _driveSong),
    );
    expect(tester.takeException(), isNull);
    await tester.showKeyboard(find.byType(CupertinoTextField));
    tester.view.padding = const FakeViewPadding(top: 28);
    tester.view.viewInsets = const FakeViewPadding(bottom: 250);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Song 11'),
      180,
      scrollable: find
          .descendant(
            of: find.byType(CustomScrollView),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.pumpAndSettle();
    expect(find.text('Song 11').hitTestable(), findsOneWidget);
    expect(
      tester.getBottomLeft(find.text('Song 11')).dy,
      lessThan(tester.getTopLeft(find.byType(MiniPlayer)).dy),
    );
    expect(find.byType(MiniPlayer), findsOneWidget);
    expect(tester.takeException(), isNull);
    appRouter.go('/library/albums?source=drive');
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
