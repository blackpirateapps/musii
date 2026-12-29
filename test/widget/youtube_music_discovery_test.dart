import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:musii/app/bootstrap/providers.dart';
import 'package:musii/core/constants/app_constants.dart';
import 'package:musii/core/error/failures.dart';
import 'package:musii/core/result/result.dart';
import 'package:musii/features/favorites/data/repositories/album_favorite_repository.dart';
import 'package:musii/features/favorites/domain/album_favorite.dart';
import 'package:musii/features/listenbrainz/presentation/listenbrainz_providers.dart';
import 'package:musii/features/authentication/domain/entities/auth_user.dart';
import 'package:musii/features/library/domain/entities/music_entities.dart';
import 'package:musii/features/library/presentation/pages/home_page.dart';
import 'package:musii/features/library/presentation/widgets/album_artwork.dart';
import 'package:musii/features/library/presentation/widgets/artist_detail_view.dart';
import 'package:musii/features/library/presentation/widgets/home_collection_page.dart';
import 'package:musii/features/library/presentation/widgets/home_sections.dart';
import 'package:musii/features/playback/domain/entities/playback_repository.dart';
import 'package:musii/features/playback/domain/entities/playback_state.dart';
import 'package:musii/features/search/presentation/pages/search_page.dart';
import 'package:musii/features/search/presentation/widgets/search_sections.dart';
import 'package:musii/features/youtube_music/data/youtube_music_client.dart';
import 'package:musii/features/youtube_music/data/youtube_music_repository.dart';
import 'package:musii/features/youtube_music/domain/youtube_music_account.dart';
import 'package:musii/features/youtube_music/domain/youtube_music_collection.dart';
import 'package:musii/features/youtube_music/presentation/youtube_music_catalog_widgets.dart';

class _Catalog extends Mock implements YouTubeMusicRepository {}

class _Playback extends Mock implements PlaybackRepository {}

class _RestoringAccount extends YouTubeMusicAccountNotifier {
  _RestoringAccount(this.pending);
  final Future<YouTubeMusicAccount?> pending;

  @override
  Future<YouTubeMusicAccount?> build() => pending;
}

class _AlbumFavorites extends Mock implements AlbumFavoriteRepository {}

const _first = Track(
  id: 'youtube_dQw4w9WgXcQ',
  youtubeVideoId: 'dQw4w9WgXcQ',
  sourceId: 'source_youtube_music',
  title: 'First song',
  normalizedTitle: 'first song',
  artistName: 'First artist',
  albumName: 'First album',
);
const _second = Track(
  id: 'youtube_kJQP7kiw5Fk',
  youtubeVideoId: 'kJQP7kiw5Fk',
  sourceId: 'source_youtube_music',
  title: 'Second song',
  normalizedTitle: 'second song',
);

const YouTubeMusicCollection _playlist = (
  browseId: 'VLPLU_O2trV7TDCISxt7rHHlTKcAHyZ-DESd',
  category: YouTubeMusicCategory.playlists,
  title: 'Featured playlist',
  subtitle: 'YouTube Music',
  artworkUrl: null,
);

Finder _seeAll(String category) => find.descendant(
  of: find.widgetWithText(HomeSectionHeader, category),
  matching: find.text('See All'),
);

YouTubeMusicDiscoveryPage _discovery(
  List<YouTubeMusicSection> sections, {
  Map<String, int> ranks = const {},
  String? nextPage,
}) => (
  shelves: [
    for (final section in sections)
      (section: section, ranks: ranks, nextPage: null),
  ],
  nextPage: nextPage,
);

void main() {
  late _Catalog catalog;
  late _Playback playback;

  setUpAll(() {
    registerFallbackValue(_first);
    registerFallbackValue(YouTubeMusicCategory.songs);
    registerFallbackValue(const YouTubeMusicAccount('Fallback'));
  });

  setUp(() {
    catalog = _Catalog();
    playback = _Playback();
    when(() => catalog.browseCommunityPlaylists(any(), any())).thenAnswer(
      (_) async => (sections: <YouTubeMusicSection>[], nextPage: null),
    );
    for (final feed in [
      YouTubeDiscoveryFeed.charts,
      YouTubeDiscoveryFeed.home,
    ]) {
      when(() => catalog.browseHome(feed, any()))
          .thenAnswer((_) async => _discovery([]));
    }
    when(() => catalog.browseHome(YouTubeDiscoveryFeed.explore, any()))
        .thenAnswer(
          (_) async => _discovery([
            (
              title: 'Quick picks',
              tracks: [_first, _second],
              collections: const <YouTubeMusicCollection>[],
            ),
          ]),
        );
    when(() => catalog.saveTracks(any())).thenAnswer((_) async {});
    when(
      () => playback.playTrack(
        any(),
        queue: any(named: 'queue'),
        queueIndex: any(named: 'queueIndex'),
      ),
    ).thenAnswer((_) async {});
  });

  Widget home({
    AuthUser? user,
    YouTubeMusicClient client = const YouTubeMusicClient(),
    AlbumFavoriteRepository? albumFavorites,
    Future<YouTubeMusicAccount?>? restoreAccount,
  }) => ProviderScope(
    overrides: [
      youtubeMusicClientProvider.overrideWithValue(client),
      if (restoreAccount != null)
        youtubeMusicAccountProvider.overrideWith(
          () => _RestoringAccount(restoreAccount),
        ),
      if (albumFavorites != null)
        albumFavoriteRepositoryProvider.overrideWithValue(albumFavorites),
      listenBrainzAccountProvider.overrideWith((_) => Stream.value(null)),
      listenBrainzStatsProvider.overrideWith(
        (_, _) async => (
          mbid: 'b1392450-e666-3926-a536-22c65f834433',
          listens: 42,
          listeners: 1200000,
        ),
      ),
      youtubeMusicRepositoryProvider.overrideWithValue(catalog),
      playbackRepositoryProvider.overrideWithValue(playback),
      playerStateProvider.overrideWith(
        (ref) => Stream.value(const PlayerStateSnapshot()),
      ),
      currentUserProvider.overrideWith((ref) => Stream.value(user)),
      playbackHistoryProvider.overrideWith((ref) => Stream.value([])),
      favoriteTracksProvider.overrideWith((ref) => Stream.value([])),
      allTracksProvider('recent').overrideWith((ref) => Stream.value([])),
      allAlbumsProvider.overrideWith((ref) => Stream.value([])),
      allArtistsProvider.overrideWith((ref) => Stream.value([])),
      savedMusicSourceProvider.overrideWith((ref) async => null),
      syncProgressProvider.overrideWith((ref) => const Stream.empty()),
      drivePlaylistsProvider.overrideWith((ref) => Stream.value([])),
      playlistsProvider.overrideWith((ref) => Stream.value([])),
    ],
    child: const CupertinoApp(home: HomePage()),
  );

  testWidgets('YouTube sign-in opens the account library and plays a mix', (
    tester,
  ) async {
    const channel = MethodChannel('test/youtube_account');
    const mix = (
      browseId: 'VLRDAMVMdQw4w9WgXcQ',
      category: YouTubeMusicCategory.playlists,
      title: 'My Supermix',
      subtitle: null,
      artworkUrl: null,
    );
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
      channel,
      (call) async => switch (call.method) {
        'signIn' => {
          'cookie': 'SAPISID=fixture',
          'name': 'YouTube listener',
          'photoUrl': 'https://yt3.ggpht.com/fixture',
        },
        _ => throw StateError('Unexpected YouTube Music call ${call.method}'),
      },
    );
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    when(() => catalog.browseLibrary(any(), YouTubeMusicCategory.songs))
        .thenAnswer(
          (_) async => (
            sections: [
              (
                title: '',
                tracks: [_first],
                collections: <YouTubeMusicCollection>[],
              ),
            ],
            nextPage: 'more-songs',
          ),
        );
    when(
      () => catalog.browseLibrary(
        any(),
        YouTubeMusicCategory.songs,
        nextPage: 'more-songs',
      ),
    ).thenAnswer(
      (_) async => (
        sections: [
          (
            title: '',
            tracks: [_first, _second],
            collections: <YouTubeMusicCollection>[],
          ),
        ],
        nextPage: null,
      ),
    );
    when(() => catalog.browseLibrary(any(), YouTubeMusicCategory.playlists))
        .thenAnswer(
          (_) async => (
            sections: [
              (title: '', tracks: <Track>[], collections: [_playlist]),
            ],
            nextPage: null,
          ),
        );
    when(() => catalog.browseMixes(any())).thenAnswer(
      (_) async => (
        sections: [
          (title: '', tracks: <Track>[], collections: [mix]),
        ],
        nextPage: null,
      ),
    );
    when(
      () => catalog.browseCollection(
        mix.browseId,
        account: any(named: 'account'),
      ),
    ).thenAnswer(
      (_) async => (
        sections: [
          (
            title: '',
            tracks: [_second],
            collections: <YouTubeMusicCollection>[],
          ),
        ],
        nextPage: null,
      ),
    );

    await tester.pumpWidget(home(client: const YouTubeMusicClient(channel)));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Sign in to YouTube Music'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sign in to YouTube Music'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('YouTube Music').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('YouTube Music').first);
    await tester.pumpAndSettle();
    expect(find.text('YouTube listener'), findsOneWidget);
    expect(find.byIcon(CupertinoIcons.play_circle), findsNothing);
    final accountPhoto = tester.widget<Image>(find.byType(Image).first);
    final photoProvider = (accountPhoto.image as ResizeImage).imageProvider;
    expect(
      (photoProvider as NetworkImage).url,
      'https://yt3.ggpht.com/fixture',
    );
    expect(find.text(mix.title), findsOneWidget);

    await tester.ensureVisible(find.text('Your Library'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Your Library'));
    await tester.pumpAndSettle();
    expect(find.text('First song'), findsOneWidget);
    await tester.tap(find.text('Load More'));
    await tester.pumpAndSettle();
    expect(find.text('First song'), findsOneWidget);
    expect(find.text('Second song'), findsOneWidget);
    final filter = find.byType(CupertinoSearchTextField);
    await tester.enterText(filter, 'first album');
    await tester.pumpAndSettle();
    expect(find.text('First song'), findsOneWidget);
    expect(find.text('Second song'), findsNothing);
    await tester.tap(find.text('Playlists'));
    await tester.pumpAndSettle();
    expect(find.text(_playlist.title), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text(mix.title));
    await tester.pumpAndSettle();
    await tester.tap(find.text(mix.title));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Second song'));
    await tester.tap(find.text('Second song'));
    await tester.pumpAndSettle();
    verify(() => playback.playTrack(_second, queue: [_second], queueIndex: 0))
        .called(1);
    await tester.pageBack();
    await tester.pumpAndSettle();

    tester
        .widget<CustomScrollView>(
          find
              .descendant(
                of: find.byType(HomePage),
                matching: find.byType(CustomScrollView),
              )
              .first,
        )
        .controller!
        .jumpTo(0);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('YouTube listener'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('YouTube listener'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sign Out'));
    await tester.pumpAndSettle();
    expect(find.text('Your Library'), findsNothing);
    expect(find.text('Sign in to YouTube Music'), findsOneWidget);
    expect(find.text(mix.title), findsNothing);
    await tester.scrollUntilVisible(
      find.text('Songs to Explore'),
      170,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Songs to Explore'), findsOneWidget);
  });

  testWidgets('signed-out YouTube Music filter plays a public recommendation', (
    tester,
  ) async {
    await tester.pumpWidget(home());
    await tester.pumpAndSettle();

    expect(find.text('Google Drive').first, findsOneWidget);
    await tester.tap(find.text('YouTube Music').first);
    await tester.pumpAndSettle();
    expect(find.text('Songs to Explore'), findsOneWidget);
    expect(find.byType(CupertinoSearchTextField), findsNothing);
    expect(
      find.byType(CupertinoSlidingSegmentedControl<YouTubeMusicCategory>),
      findsNothing,
    );
    expect(find.text('First artist'), findsOneWidget);
    await tester.tap(find.text('Second song'));
    await tester.pumpAndSettle();
    verifyInOrder([
      () => catalog.saveTracks([_first, _second]),
      () =>
          playback.playTrack(_second, queue: [_first, _second], queueIndex: 1),
    ]);
  });

  testWidgets('Home song selection queues the chosen songs in tap order', (
    tester,
  ) async {
    final tracks = [_second, _first];
    when(() => catalog.saveTracks(tracks, preserveExisting: true))
        .thenAnswer((_) async {});
    when(() => playback.addTracksToQueue(tracks, next: true))
        .thenAnswer((_) async {});
    await tester.pumpWidget(home());
    await tester.pumpAndSettle();
    await tester.tap(find.text('YouTube Music').first);
    await tester.pumpAndSettle();

    await tester.longPress(find.text(_second.title));
    await tester.pumpAndSettle();
    expect(find.text('1 selected'), findsOneWidget);
    await tester.ensureVisible(find.text(_first.title));
    await tester.tap(find.text(_first.title));
    await tester.pumpAndSettle();
    expect(find.text('2 selected'), findsOneWidget);
    await tester.tap(find.text('Play Next'));
    await tester.pumpAndSettle();
    verifyInOrder([
      () => catalog.saveTracks(tracks, preserveExisting: true),
      () => playback.addTracksToQueue(tracks, next: true),
    ]);
    verifyNever(
      () => playback.playTrack(
        any(),
        queue: any(named: 'queue'),
        queueIndex: any(named: 'queueIndex'),
      ),
    );
    expect(find.text('2 selected'), findsNothing);
  });

  testWidgets(
    'album detail plays and shuffles tracks and reflects favourites',
    (tester) async {
      const album = (
        browseId: 'MPREb_123',
        category: YouTubeMusicCategory.albums,
        title: 'Featured album',
        subtitle: null,
        artworkUrl: null,
      );
      const playlistId = 'OLAK5uy_fixture';
      const identity = (source: AlbumSource.youtube, id: playlistId);
      final tracks = [_first, _second.copyWith(albumName: album.title)];
      final favorites = _AlbumFavorites();
      final changes = StreamController<bool>();
      addTearDown(changes.close);
      changes.add(false);
      when(() => favorites.watchIsFavorite(identity))
          .thenAnswer((_) => changes.stream);
      const storedAlbum = (
        identity: identity,
        browseId: 'MPREb_123',
        title: 'Featured album',
        artist: 'Album artist',
        year: 2007,
        artworkPath: null,
        artworkUrl: null,
      );
      for (final selected in [true, false]) {
        when(() => favorites.setFavorite(storedAlbum, selected))
            .thenAnswer((_) async {
              changes.add(selected);
              return const Success(null);
            });
      }
      when(() => catalog.browseHome(YouTubeDiscoveryFeed.explore, any()))
          .thenAnswer(
            (_) async => _discovery([
              (title: 'Featured', tracks: <Track>[], collections: [album]),
            ]),
          );
      when(() => catalog.browseAlbum(album)).thenAnswer(
        (_) async => (
          tracks: tracks,
          header: (
            title: album.title,
            artist: 'Album artist',
            artistId: 'UCartist',
            artworkUrl: null,
            year: 2007,
            canonicalBrowseId: album.browseId,
            playlistId: playlistId,
          ),
          nextPage: null,
        ),
      );
      when(() => playback.playCollection(tracks, startIndex: 1, shuffle: false))
          .thenAnswer((_) async {});
      when(() => playback.playCollection(tracks, startIndex: 0, shuffle: true))
          .thenAnswer((_) async {});

      await tester.pumpWidget(home(albumFavorites: favorites));
      await tester.pumpAndSettle();
      await tester.tap(find.text('YouTube Music').first);
      await tester.pumpAndSettle();
      expect(_seeAll('Albums to Explore'), findsNothing);
      await tester.tap(find.text(album.title));
      await tester.pumpAndSettle();
      expect(find.text('Album artist'), findsOneWidget);
      expect(find.text('YouTube Music · 2007'), findsOneWidget);
      expect(find.text('42'), findsOneWidget);
      expect(find.text('1.2M'), findsOneWidget);
      expect(find.text('Global listens'), findsOneWidget);

      const launcher = MethodChannel('plugins.flutter.io/url_launcher');
      final messenger = tester.binding.defaultBinaryMessenger;
      final opened = <String>[];
      messenger.setMockMethodCallHandler(launcher, (call) async {
        opened.add(call.arguments['url'] as String);
        return true;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(launcher, null));
      await tester.tap(find.bySemanticsLabel('Album options'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.widgetWithText(CupertinoActionSheetAction, 'View on ListenBrainz'),
      );
      await tester.pumpAndSettle();
      expect(
        opened.single,
        'https://listenbrainz.org/album/b1392450-e666-3926-a536-22c65f834433/',
      );

      await tester.tap(find.bySemanticsLabel('Add album to favourites'));
      await tester.pumpAndSettle();
      verify(() => favorites.setFavorite(storedAlbum, true)).called(1);
      expect(find.byIcon(CupertinoIcons.heart_fill), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('Remove album from favourites'));
      await tester.pumpAndSettle();
      verify(() => favorites.setFavorite(storedAlbum, false)).called(1);

      await tester.scrollUntilVisible(
        find.text('Second song'),
        100,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.tap(find.text('Second song'));
      await tester.pumpAndSettle();
      verifyInOrder([
        () => catalog.saveTracks(tracks),
        () => playback.playCollection(tracks, startIndex: 1, shuffle: false),
      ]);
      await tester.ensureVisible(find.text('Shuffle'));
      await tester.tap(find.text('Shuffle'));
      await tester.pumpAndSettle();
      verify(
        () => playback.playCollection(tracks, startIndex: 0, shuffle: true),
      ).called(1);
    },
  );

  testWidgets('connected Home can switch between Drive and YouTube Music', (
    tester,
  ) async {
    await tester.pumpWidget(
      home(
        user: const AuthUser(id: 'drive-id', email: 'owner@example.com'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Google Drive'), findsOneWidget);
    expect(find.text('Recently Played'), findsNothing);

    await tester.tap(find.text('YouTube Music').first);
    await tester.pumpAndSettle();
    expect(find.text('Songs to Explore'), findsOneWidget);

    await tester.tap(find.text('Google Drive'));
    await tester.pumpAndSettle();
    expect(find.text('Songs to Explore'), findsNothing);
    expect(find.text('Select Music Folder'), findsOneWidget);
  });

  testWidgets('Home playlist loads more songs and plays the visible queue', (
    tester,
  ) async {
    when(() => catalog.browseHome(YouTubeDiscoveryFeed.explore, any()))
        .thenAnswer(
          (_) async => _discovery([
            (title: 'Featured', tracks: <Track>[], collections: [_playlist]),
          ]),
        );
    when(() => catalog.browseCollection(_playlist.browseId)).thenAnswer(
      (_) async => (
        sections: [
          (
            title: '',
            tracks: [_first],
            collections: <YouTubeMusicCollection>[],
          ),
        ],
        nextPage: 'more',
      ),
    );
    when(() => catalog.browseCollection(_playlist.browseId, nextPage: 'more'))
        .thenAnswer(
          (_) async => (
            sections: [
              (
                title: '',
                tracks: [_second],
                collections: <YouTubeMusicCollection>[],
              ),
            ],
            nextPage: null,
          ),
        );
    when(() => catalog.saveTracks([_first, _second], preserveExisting: true))
        .thenAnswer((_) async {});
    when(() => playback.addTracksToQueue([_first, _second]))
        .thenAnswer((_) async {});
    await tester.pumpWidget(home());
    await tester.pumpAndSettle();
    await tester.tap(find.text('YouTube Music').first);
    await tester.pumpAndSettle();
    expect(_seeAll('Featured Playlists'), findsNothing);
    await tester.tap(find.text(_playlist.title));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Add to Queue'));
    await tester.tap(find.text('Add to Queue'));
    await tester.pumpAndSettle();
    verifyInOrder([
      () => catalog.saveTracks([_first, _second], preserveExisting: true),
      () => playback.addTracksToQueue([_first, _second]),
    ]);
    expect(find.text('Added to Queue'), findsOneWidget);
    await tester.ensureVisible(find.text('Load More'));
    await tester.tap(find.text('Load More'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Second song'));
    await tester.tap(find.text('Second song'));
    await tester.pumpAndSettle();
    verify(
      () =>
          playback.playTrack(_second, queue: [_first, _second], queueIndex: 1),
    ).called(1);
  });

  testWidgets('artist redesign keeps catalog shelves and paginated results', (
    tester,
  ) async {
    const artist = (
      browseId: 'UC_artist',
      category: YouTubeMusicCategory.artists,
      title: 'Catalog Artist',
      subtitle: null,
      artworkUrl: null,
    );
    final songs = [
      _first,
      for (var index = 2; index <= 4; index++)
        _second.copyWith(
          id: 'artist_catalog_$index',
          title: 'Catalog song $index',
        ),
    ];
    when(() => catalog.browseCollection(artist.browseId)).thenAnswer(
      (_) async => (
        sections: [
          (
            title: 'Songs',
            tracks: songs,
            collections: <YouTubeMusicCollection>[],
          ),
          (title: 'Playlists', tracks: <Track>[], collections: [_playlist]),
        ],
        nextPage: 'artist-continuation',
      ),
    );
    when(
      () => catalog.browseCollection(
        artist.browseId,
        nextPage: 'artist-continuation',
      ),
    ).thenAnswer(
      (_) async => (
        sections: [
          (
            title: 'Singles',
            tracks: [_second],
            collections: <YouTubeMusicCollection>[],
          ),
        ],
        nextPage: null,
      ),
    );
    when(() => playback.playCollection(songs, startIndex: 0, shuffle: true))
        .thenAnswer((_) async {});
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          listenBrainzStatsProvider.overrideWith((_, _) async => null),
          youtubeMusicRepositoryProvider.overrideWithValue(catalog),
          playbackRepositoryProvider.overrideWithValue(playback),
          playerStateProvider.overrideWith(
            (_) => Stream.value(const PlayerStateSnapshot()),
          ),
        ],
        child: CupertinoApp(
          home: CupertinoPageScaffold(
            child: Builder(
              builder: (context) => Center(
                child: CupertinoButton(
                  onPressed: () => openYouTubeMusicCollection(context, artist),
                  child: const Text('Open Artist'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open Artist'));
    await tester.pumpAndSettle();
    expect(find.byType(ArtistDetailView), findsOneWidget);
    expect(find.text('Top Songs'), findsOneWidget);
    expect(find.text('Catalog song 4'), findsNothing);
    await tester.tap(find.text('Shuffle'));
    await tester.pumpAndSettle();
    verify(() => catalog.saveTracks(songs)).called(1);
    verify(() => playback.playCollection(songs, startIndex: 0, shuffle: true))
        .called(1);
    await tester.tap(_seeAll('Top Songs'));
    await tester.pumpAndSettle();
    expect(find.text('Catalog song 4'), findsOneWidget);
    final scrollable = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(
      find.text(_playlist.title),
      160,
      scrollable: scrollable,
    );
    expect(find.text('Playlists'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Load More'),
      160,
      scrollable: scrollable,
    );
    await tester.tap(find.text('Load More'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Singles'),
      120,
      scrollable: scrollable,
    );
    expect(find.text('Second song'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'fresh All Music orders charts and fallback shelves and pages their own data',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(393, 1500);
      addTearDown(tester.view.reset);
      const album = (
        browseId: 'MPREb_album',
        category: YouTubeMusicCategory.albums,
        title: 'Regional Album',
        subtitle: null,
        artworkUrl: null,
      );
      const artist = (
        browseId: 'UC_artist',
        category: YouTubeMusicCategory.artists,
        title: 'Regional Artist',
        subtitle: null,
        artworkUrl: null,
      );
      when(() => catalog.browseHome(YouTubeDiscoveryFeed.charts, any()))
          .thenAnswer(
            (_) async => _discovery(
              [
                (
                  title: 'Charts',
                  tracks: [_first, _first],
                  collections: [artist, _playlist],
                ),
              ],
              ranks: {_first.youtubeVideoId!: 7},
              nextPage: 'chart-next',
            ),
          );
      when(
        () => catalog.browseHome(
          YouTubeDiscoveryFeed.charts,
          any(),
          nextPage: 'chart-next',
        ),
      ).thenAnswer(
        (_) async => _discovery(
          [
            (title: '', tracks: [_first, _second], collections: []),
          ],
          ranks: {_first.youtubeVideoId!: 7, _second.youtubeVideoId!: 11},
        ),
      );
      when(() => catalog.browseHome(YouTubeDiscoveryFeed.explore, any()))
          .thenAnswer(
            (_) async => _discovery([
              (
                title: 'Regional picks',
                tracks: [_second],
                collections: [album, artist],
              ),
            ]),
          );

      await tester.pumpWidget(home());
      await tester.pumpAndSettle();
      final headings = tester.widgetList<HomeSectionHeader>(
        find.byType(HomeSectionHeader),
      );
      expect(headings.map((heading) => heading.title), [
        'Trending on YouTube Music',
        'Top Songs',
        'Top Artists',
        'Albums to Explore',
        'Trending Playlists',
      ]);
      expect(find.text('Recently Played'), findsNothing);
      expect(find.text('First song'), findsOneWidget);
      expect(find.text('Second song'), findsNothing);
      expect(find.text('7'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('Musii Jam')).dy,
        lessThan(tester.getTopLeft(find.text('Top Songs')).dy),
      );
      expect(
        tester.getTopLeft(find.text('Connect Google Drive')).dy,
        greaterThan(tester.getTopLeft(find.text('Trending Playlists')).dy),
      );
      expect(_seeAll('Albums to Explore'), findsNothing);

      tester.view.physicalSize = const Size(393, 740);
      await tester.pumpAndSettle();
      final scroll = tester
          .widget<CustomScrollView>(find.byType(CustomScrollView))
          .controller!;
      scroll.jumpTo(20);
      await tester.pumpAndSettle();
      await tester.tap(_seeAll('Top Songs'));
      await tester.pumpAndSettle();
      expect(
        find.widgetWithText(CupertinoNavigationBar, 'Top Songs'),
        findsOneWidget,
      );
      await tester.tap(find.text('Load More'));
      await tester.pumpAndSettle();
      expect(find.text('First song'), findsOneWidget);
      expect(find.text('Second song'), findsOneWidget);
      expect(find.text('11'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(scroll.offset, 20);
    },
  );

  for (final (category, feed, title) in [
    (YouTubeMusicCategory.artists, YouTubeDiscoveryFeed.charts, 'Top Artists'),
    (
      YouTubeMusicCategory.albums,
      YouTubeDiscoveryFeed.explore,
      'Albums to Explore',
    ),
    (
      YouTubeMusicCategory.playlists,
      YouTubeDiscoveryFeed.charts,
      'Trending Playlists',
    ),
  ]) {
    testWidgets('Home See All opens $title and appends matching results', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(393, 1150);
      addTearDown(tester.view.reset);
      YouTubeMusicCollection item(int index) => (
        browseId: 'collection-${category.name}-$index',
        category: category,
        title: 'Catalog ${category.name} $index',
        subtitle: 'Provider credit $index',
        artworkUrl: null,
      );
      when(() => catalog.browseHome(feed, any())).thenAnswer(
        (_) async => _discovery([
          (title: title, tracks: [], collections: [item(1), item(2)]),
        ], nextPage: 'more'),
      );
      when(() => catalog.browseHome(feed, any(), nextPage: 'more')).thenAnswer(
        (_) async => _discovery([
          (title: '', tracks: [], collections: [item(2), item(3)]),
        ], nextPage: 'more'),
      );

      await tester.pumpWidget(home());
      await tester.pumpAndSettle();
      await tester.ensureVisible(_seeAll(title));
      await tester.tap(_seeAll(title));
      await tester.pumpAndSettle();
      expect(find.byType(CupertinoSliverNavigationBar), findsOneWidget);
      expect(
        find.byType(
          category == YouTubeMusicCategory.playlists
              ? HomePlaylistList
              : HomeCollectionGrid,
        ),
        findsOneWidget,
      );
      final artwork = tester.widget<AlbumArtwork>(
        find.byType(AlbumArtwork).first,
      );
      expect(
        artwork.borderRadius,
        category == YouTubeMusicCategory.artists
            ? artwork.size / 2
            : AppRadii.small,
      );
      expect(find.text('Provider credit 1'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('Load More'), 140);
      await tester.tap(find.text('Load More'));
      await tester.pumpAndSettle();
      expect(find.text(item(2).title), findsOneWidget);
      expect(find.text(item(3).title), findsOneWidget);
      expect(find.text('Load More'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Home retries offline discovery and retains data by region', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(393, 1024);
    addTearDown(tester.view.reset);
    tester.platformDispatcher.localesTestValue = const [Locale('en', 'IN')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    final restore = Completer<YouTubeMusicAccount?>();
    final firstResponse = Completer<YouTubeMusicDiscoveryPage>();
    var indiaAttempts = 0;

    for (final feed in YouTubeDiscoveryFeed.values) {
      when(() => catalog.browseHome(feed, 'IN')).thenAnswer((_) {
        if (feed == YouTubeDiscoveryFeed.explore && indiaAttempts++ == 1) {
          return firstResponse.future;
        }
        return Future.error(const NetworkFailure('Offline'));
      });
    }
    when(() => catalog.browseHome(YouTubeDiscoveryFeed.explore, 'US'))
        .thenAnswer(
          (_) async => _discovery([
            (title: 'US recommendations', tracks: [_second], collections: []),
          ]),
        );

    await tester.pumpWidget(home(restoreAccount: restore.future));
    await tester.pumpAndSettle();
    expect(find.text('Could not load YouTube Music discovery'), findsOneWidget);
    expect(find.text('Sign in to YouTube Music'), findsNothing);
    await tester.tap(find.text('Retry'));
    await tester.pump();
    expect(
      find.bySemanticsLabel('Loading YouTube Music discovery'),
      findsOneWidget,
    );

    tester.platformDispatcher.localesTestValue = const [Locale('en', 'US')];
    await tester.pumpAndSettle();
    expect(find.text('Second song'), findsOneWidget);
    expect(find.text('Sign in to YouTube Music'), findsNothing);
    firstResponse.complete(
      _discovery([
        (title: 'India recommendations', tracks: [_first], collections: []),
      ]),
    );
    await tester.pumpAndSettle();
    expect(find.text('Second song'), findsOneWidget);
    expect(find.text('First song'), findsNothing);

    tester.platformDispatcher.localesTestValue = const [Locale('en', 'IN')];
    await tester.pumpAndSettle();
    expect(find.text('First song'), findsOneWidget);
    expect(find.text('Second song'), findsNothing);
    expect(find.text('Discover on YouTube Music'), findsOneWidget);
    expect(find.text('Top Songs'), findsNothing);
    restore.complete(null);
    await tester.pumpAndSettle();
    expect(find.text('Sign in to YouTube Music'), findsOneWidget);

    final refresh = tester.widget<CupertinoSliverRefreshControl>(
      find.byType(CupertinoSliverRefreshControl, skipOffstage: false),
    );
    await refresh.onRefresh!();
    await tester.pumpAndSettle();
    expect(find.text('First song'), findsOneWidget);
    expect(find.text('Could not refresh Explore'), findsOneWidget);
    expect(indiaAttempts, 3);
  });

  testWidgets(
    'search discards stale queries and queues paginated results once',
    (tester) async {
      when(() => catalog.searchCollections(any(), any())).thenAnswer(
        (_) async => (collections: <YouTubeMusicCollection>[], nextPage: null),
      );
      final oldSearch = Completer<YouTubeMusicSearchPage>();
      when(() => catalog.searchSongs('old'))
          .thenAnswer((_) => oldSearch.future);
      when(() => catalog.searchSongs('new'))
          .thenAnswer((_) async => (tracks: [_first], nextPage: 'page-2'));
      when(() => catalog.searchSongs('new', nextPage: 'page-2'))
          .thenAnswer((_) async => (tracks: [_first, _second], nextPage: null));
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            currentUserProvider.overrideWith((ref) => Stream.value(null)),
            youtubeMusicRepositoryProvider.overrideWithValue(catalog),
            playbackRepositoryProvider.overrideWithValue(playback),
            playerStateProvider.overrideWith(
              (ref) => Stream.value(const PlayerStateSnapshot()),
            ),
          ],
          child: const CupertinoApp(home: SearchPage()),
        ),
      );
      await tester.pumpAndSettle();
      final search = find.byType(CupertinoSearchTextField);
      await tester.enterText(search, 'old');
      await tester.pump(const Duration(milliseconds: 300));
      await tester.enterText(search, 'new');
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
      oldSearch.complete((tracks: [_second], nextPage: null));
      await tester.pumpAndSettle();
      expect(find.text('Second song'), findsNothing);

      expect(
        find.widgetWithText(SearchSourceHeading, 'Google Drive'),
        findsNothing,
      );
      expect(
        find.widgetWithText(SearchSourceHeading, 'YouTube Music'),
        findsOneWidget,
      );
      await tester.tap(find.text('View All'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Load More Songs'));
      await tester.pumpAndSettle();
      expect(find.text('First song'), findsOneWidget);
      expect(find.text('Second song'), findsOneWidget);
      await tester.tap(find.text('Second song'));
      await tester.pumpAndSettle();
      verify(
        () => playback.playTrack(
          _second,
          queue: [_first, _second],
          queueIndex: 1,
        ),
      ).called(1);
    },
  );
}
