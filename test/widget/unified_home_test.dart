import 'dart:async';
import 'dart:ui' show Tristate;

import 'package:flutter/cupertino.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mocktail/mocktail.dart';
import 'package:musii/app/bootstrap/providers.dart';
import 'package:musii/app/router/app_router.dart';
import 'package:musii/app/theme/app_theme.dart';
import 'package:musii/core/error/failures.dart';
import 'package:musii/features/authentication/domain/entities/auth_user.dart';
import 'package:musii/features/jam/data/jam_chat.dart';
import 'package:musii/features/jam/data/jam_controller.dart';
import 'package:musii/features/jam/data/jam_media.dart';
import 'package:musii/features/jam/data/jam_transport.dart';
import 'package:musii/features/jam/domain/jam_protocol.dart';
import 'package:musii/features/jam/presentation/jam_providers.dart';
import 'package:musii/features/jam/presentation/jam_sheet.dart';
import 'package:musii/features/last_fm/presentation/providers/last_fm_providers.dart';
import 'package:musii/features/library/domain/entities/music_entities.dart';
import 'package:musii/features/library/presentation/pages/home_page.dart';
import 'package:musii/features/library/presentation/providers/home_feed_provider.dart';
import 'package:musii/features/settings/data/repositories/settings_repository_impl.dart';
import 'package:musii/features/library/presentation/widgets/home_artwork_card.dart';
import 'package:musii/features/library/presentation/widgets/home_jam_card.dart';
import 'package:musii/features/library/presentation/widgets/home_collection_page.dart';
import 'package:musii/features/library/presentation/widgets/home_sections.dart';
import 'package:musii/features/library/presentation/widgets/song_row.dart';
import 'package:musii/features/musii_profile/domain/musii_profile.dart';
import 'package:musii/features/musii_profile/presentation/musii_avatar.dart';
import 'package:musii/features/playback/domain/entities/playback_repository.dart';
import 'package:musii/features/playback/domain/entities/playback_state.dart';
import 'package:musii/features/playback/presentation/pages/now_playing_page.dart';
import 'package:musii/features/playback/presentation/widgets/mini_player.dart';
import 'package:musii/features/recently_played/domain/recent_playback.dart';
import 'package:musii/features/youtube_music/data/youtube_music_client.dart';
import 'package:musii/features/youtube_music/data/youtube_music_repository.dart';
import 'package:musii/features/youtube_music/domain/youtube_music_account.dart';
import 'package:musii/features/youtube_music/domain/youtube_music_collection.dart';

class _Catalog extends Mock implements YouTubeMusicRepository {}

class _Playback extends Mock implements PlaybackRepository {}

class _Settings extends Mock implements SettingsRepository {}

class _HomeJam extends Mock implements JamController {}

class _HomeJamTransport extends Mock implements JamTransport {}

class _Account extends YouTubeMusicAccountNotifier {
  _Account(this.initial);
  final YouTubeMusicAccount? initial;

  @override
  Future<YouTubeMusicAccount?> build() async => initial;

  void setAccount(YouTubeMusicAccount? account) => state = AsyncData(account);
}

const _drive = Track(
  id: 'drive_recording',
  driveFileId: 'drive_recording',
  sourceId: 'source_gdrive_drive',
  title: 'Shared Title',
  normalizedTitle: 'shared title',
  artistName: 'Shared Artist',
  albumName: 'Drive Album',
  durationMs: 190000,
  format: 'flac',
);

const _youtube = Track(
  id: 'youtube_recording01',
  youtubeVideoId: 'recording01',
  sourceId: 'source_youtube_music',
  title: 'Shared Title',
  normalizedTitle: 'shared title',
  artistName: 'Shared Artist',
  durationMs: 190000,
);

const _playing = Track(
  id: 'youtube_playing001',
  youtubeVideoId: 'playing001',
  sourceId: 'source_youtube_music',
  title: 'Currently Playing',
  normalizedTitle: 'currently playing',
  artistName: 'Player Artist',
  durationMs: 235000,
);

const _resumePosition = Duration(seconds: 52);
const _history = <RecentPlayback>[
  (track: _drive, resumePosition: _resumePosition),
  (track: _youtube, resumePosition: null),
];

YouTubeMusicBrowsePage _mixPage(List<String> names, {String? nextPage}) => (
  sections: [
    (
      title: '',
      tracks: <Track>[],
      collections: [
        for (final name in names)
          (
            browseId: 'VL${name.replaceAll(' ', '')}',
            category: YouTubeMusicCategory.playlists,
            title: name,
            subtitle: null,
            artworkUrl: null,
          ),
      ],
    ),
  ],
  nextPage: nextPage,
);

Finder _section(String title) => find.widgetWithText(HomeSectionHeader, title);
Finder _seeAll(String title) =>
    find.descendant(of: _section(title), matching: find.text('See All'));
Finder _source(String title) => find
    .descendant(
      of: find.byType(HomePage),
      matching: find.widgetWithText(CupertinoButton, title),
    )
    .first;

void main() {
  late _Catalog catalog;
  late _Playback playback;

  setUpAll(() {
    registerFallbackValue(_drive);
    registerFallbackValue(Duration.zero);
    registerFallbackValue(const YouTubeMusicAccount('Fixture Account'));
    registerFallbackValue(const JamInvite('fixture', 'fixture'));
    registerFallbackValue(JamAction.play);
  });

  setUp(() {
    catalog = _Catalog();
    playback = _Playback();
    when(() => catalog.browseCommunityPlaylists(any(), any()))
        .thenAnswer((_) async => _mixPage([]));
    for (final feed in YouTubeDiscoveryFeed.values) {
      when(() => catalog.browseHome(feed, any())).thenAnswer(
        (_) async => (
          shelves: [
            if (feed == YouTubeDiscoveryFeed.explore)
              (
                section: (
                  title: 'Regional Picks',
                  tracks: [_youtube.copyWith(title: 'Public Song')],
                  collections: <YouTubeMusicCollection>[],
                ),
                ranks: <String, int>{},
                nextPage: null,
              ),
          ],
          nextPage: null,
        ),
      );
    }
    when(
      () => playback.playTrack(
        any(),
        queue: any(named: 'queue'),
        queueIndex: any(named: 'queueIndex'),
        initialPosition: any(named: 'initialPosition'),
      ),
    ).thenAnswer((_) async {});
  });

  Future<ProviderContainer> mount(
    WidgetTester tester, {
    YouTubeMusicAccount? account,
    PlayerStateSnapshot player = const PlayerStateSnapshot(),
    Stream<PlayerStateSnapshot>? playerUpdates,
    bool shell = false,
    bool driveConnected = true,
    Brightness brightness = Brightness.dark,
    SettingsRepository? settings,
    List<RecentPlayback> history = _history,
    JamController? jam,
    double textScale = 1,
    bool reduceMotion = false,
  }) async {
    if (settings == null) {
      final preferences = _Settings();
      when(preferences.getHomeSource).thenAnswer((_) async => null);
      when(() => preferences.setHomeSource(any())).thenAnswer((_) async {});
      settings = preferences;
    }
    final theme = brightness == Brightness.dark
        ? AppTheme.darkTheme
        : AppTheme.lightTheme;
    Widget scaled(BuildContext context, Widget? child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(
        textScaler: TextScaler.linear(textScale),
        disableAnimations: reduceMotion,
      ),
      child: child!,
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          settingsRepositoryProvider.overrideWithValue(settings),
          if (jam != null) jamControllerProvider.overrideWithValue(jam),
          playbackRepositoryProvider.overrideWithValue(playback),
          playerStateProvider.overrideWith(
            (_) => playerUpdates ?? Stream.value(player),
          ),
          youtubeMusicRepositoryProvider.overrideWithValue(catalog),
          youtubeMusicAccountProvider.overrideWith(() => _Account(account)),
          currentUserProvider.overrideWith(
            (_) => Stream.value(
              driveConnected
                  ? const AuthUser(id: 'drive', email: 'library@test.example')
                  : null,
            ),
          ),
          playbackHistoryProvider.overrideWith((_) => Stream.value(history)),
          favoriteTracksProvider.overrideWith((_) => Stream.value([])),
          allTracksProvider('recent')
              .overrideWith((_) => Stream.value([_drive, _youtube])),
          allTracksProvider(null).overrideWith((_) => Stream.value([])),
          allAlbumsProvider.overrideWith((_) => Stream.value([])),
          allArtistsProvider.overrideWith((_) => Stream.value([])),
          playlistsProvider.overrideWith((_) => Stream.value([])),
          drivePlaylistsProvider.overrideWith((_) => Stream.value([])),
          syncProgressProvider.overrideWith((_) => const Stream.empty()),
          savedMusicSourceProvider.overrideWith((_) async => null),
          isTrackFavoriteProvider.overrideWith((_, _) => Stream.value(false)),
          lastScrobbledTrackProvider.overrideWith((_) => Stream.value(null)),
          inlineLyricsEnabledProvider.overrideWith(_NoLyrics.new),
        ],
        child: shell
            ? CupertinoApp.router(
                routerConfig: appRouter,
                theme: theme,
                builder: scaled,
              )
            : CupertinoApp(
                theme: theme,
                home: const HomePage(),
                builder: scaled,
              ),
      ),
    );
    await tester.pumpAndSettle();
    return ProviderScope.containerOf(tester.element(find.byType(HomePage)));
  }

  testWidgets(
    'All Music shows both canonical IDs and resumes the latest eligible track',
    (tester) async {
      await mount(tester);
      expect(
        tester.getSemantics(find.text('All Music')).flagsCollection.isSelected,
        Tristate.isTrue,
      );
      expect(find.bySemanticsLabel('Playback position'), findsNothing);

      final driveCard = find.byWidgetPredicate(
        (widget) =>
            widget is HomeArtworkCard && widget.key == ValueKey(_drive.id),
      );
      final youtubeCard = find.byWidgetPredicate(
        (widget) =>
            widget is HomeArtworkCard && widget.key == ValueKey(_youtube.id),
      );
      expect(
        find.descendant(of: driveCard, matching: find.text('Google Drive')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: youtubeCard, matching: find.text('YouTube Music')),
        findsOneWidget,
      );
      expect(
        tester.getTopLeft(driveCard).dx,
        lessThan(tester.getTopLeft(youtubeCard).dx),
      );
      await tester.tap(find.bySemanticsLabel('Play Shared Title'));
      verify(() => playback.playTrack(_drive, initialPosition: _resumePosition))
          .called(1);

      await tester.tap(youtubeCard);
      verify(
        () => playback.playTrack(
          _youtube,
          queue: [_drive, _youtube],
          queueIndex: 1,
        ),
      ).called(1);

      await tester.tap(_seeAll('Recently Played'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widgetList<SongRow>(find.byType(SongRow))
            .map((row) => row.track.id),
        [_drive.id, _youtube.id],
      );
      await tester.pageBack();
      await tester.pumpAndSettle();

      await tester.tap(_source('Google Drive'));
      await tester.pumpAndSettle();
      expect(find.byKey(ValueKey(_youtube.id)), findsNothing);
      await tester.tap(_seeAll('Recently Played'));
      await tester.pumpAndSettle();
      expect(
        tester.widgetList<SongRow>(find.byType(SongRow)).single.track.id,
        _drive.id,
      );
    },
  );

  testWidgets(
    'private mixes keep their account and disappear on expiry or account change',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(393, 1400);
      addTearDown(tester.view.reset);
      const first = YouTubeMusicAccount('Same display name');
      final second = YouTubeMusicAccount(first.name);
      final oldRequest = Completer<YouTubeMusicBrowsePage>();
      var firstCalls = 0;
      when(() => catalog.browseMixes(first)).thenAnswer((_) {
        return firstCalls++ == 0
            ? Future.value(_mixPage(['First Mix']))
            : oldRequest.future;
      });
      when(() => catalog.browseMixes(second)).thenAnswer(
        (_) async => _mixPage(['New Mix', 'Second Mix', 'Third Mix']),
      );

      final container = await mount(tester, account: first);
      final session =
          container.read(youtubeMusicAccountProvider.notifier) as _Account;
      await tester.tap(_source('YouTube Music'));
      await tester.pumpAndSettle();
      expect(container.read(homeSourceProvider), HomeSource.youtube);
      expect(find.text('First Mix'), findsOneWidget);
      expect(find.text('Your Library'), findsOneWidget);
      expect(_seeAll('Mixes for You'), findsOneWidget);
      expect(
        tester.getTopLeft(_section('Recently Played')).dy,
        lessThan(tester.getTopLeft(_section('Mixes for You')).dy),
      );

      container.invalidate(youtubeMusicMixesProvider(first));
      await tester.pump();
      expect(find.text('First Mix'), findsOneWidget);

      session.setAccount(second);
      await tester.pumpAndSettle();
      expect(find.text('First Mix'), findsNothing);
      expect(find.text('New Mix'), findsOneWidget);
      expect(find.text('Second Mix'), findsOneWidget);
      expect(find.text('Third Mix'), findsOneWidget);
      expect(_seeAll('Mixes for You'), findsOneWidget);
      oldRequest.completeError(
        const AuthenticationFailure('Expired old account'),
      );
      await tester.pumpAndSettle();
      expect(find.text('New Mix'), findsOneWidget);

      await tester.tap(_seeAll('Mixes for You'));
      await tester.pumpAndSettle();
      expect(find.text('Third Mix'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();

      when(() => catalog.browseMixes(second))
          .thenThrow(const DriveApiFailure('Offline'));
      container.invalidate(youtubeMusicMixesProvider(second));
      await tester.pumpAndSettle();
      expect(find.text('Could not load mixes'), findsOneWidget);
      expect(container.read(activeYouTubeMusicAccountProvider), same(second));
      expect(container.read(homeSourceProvider), HomeSource.youtube);
      expect(find.text('New Mix'), findsOneWidget);
      expect(find.text('Reconnect YouTube Music'), findsNothing);

      when(() => catalog.browseMixes(second))
          .thenThrow(const AuthenticationFailure('Expired'));
      await tester.ensureVisible(find.text('Retry'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(find.text('Your Library'), findsNothing);
      expect(find.text('New Mix'), findsNothing);
      expect(find.text('Reconnect YouTube Music'), findsOneWidget);
      expect(_section('Songs to Explore'), findsOneWidget);
    },
  );

  testWidgets('mixes fill a four-item preview and resume paging in See All', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(393, 1000);
    addTearDown(tester.view.reset);
    const account = YouTubeMusicAccount('Mix Listener');
    when(() => catalog.browseMixes(account))
        .thenAnswer((_) async => _mixPage(['Mix One'], nextPage: 'preview'));
    when(() => catalog.browseMixes(account, nextPage: 'preview')).thenAnswer(
      (_) async => _mixPage([
        'Mix One',
        'Mix Two',
        'Mix Three',
        'Mix Four',
        'Mix Five',
      ], nextPage: 'detail'),
    );
    when(() => catalog.browseMixes(account, nextPage: 'detail'))
        .thenAnswer((_) async => _mixPage(['Mix Six'], nextPage: 'detail'));

    await mount(tester, account: account);
    final seeAll = _seeAll('Mixes for You');
    await tester.ensureVisible(seeAll);
    for (final name in ['Mix One', 'Mix Two', 'Mix Three', 'Mix Four']) {
      expect(find.text(name), findsOneWidget);
    }
    expect(find.text('Mix Five'), findsNothing);
    await tester.tap(seeAll);
    await tester.pumpAndSettle();
    expect(find.byType(CupertinoSliverNavigationBar), findsOneWidget);
    expect(find.byType(HomeCollectionGrid), findsOneWidget);
    expect(find.text('Mix Five'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Load More'), 180);
    await tester.tap(find.text('Load More'));
    await tester.pumpAndSettle();
    expect(find.text('Mix Six'), findsOneWidget);
    expect(find.text('Load More'), findsNothing);
    verify(() => catalog.browseMixes(account)).called(1);
  });

  testWidgets('community playlists use only the active account', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(393, 1400);
    addTearDown(tester.view.reset);
    const first = YouTubeMusicAccount('First listener');
    const second = YouTubeMusicAccount('Second listener');
    final continuation = Completer<YouTubeMusicBrowsePage>();
    when(() => catalog.browseMixes(any()))
        .thenAnswer((_) async => _mixPage([]));
    when(() => catalog.browseCommunityPlaylists(first, any())).thenAnswer(
      (_) async => _mixPage(['First Community Mix'], nextPage: 'more'),
    );
    when(() => catalog.browseCommunityPlaylists(first, any(), nextPage: 'more'))
        .thenAnswer((_) => continuation.future);
    when(() => catalog.browseCommunityPlaylists(second, any()))
        .thenAnswer((_) async => _mixPage(['Second Community Mix']));
    final container = await mount(tester);
    final session =
        container.read(youtubeMusicAccountProvider.notifier) as _Account;
    const title = 'Trending Community Playlists';
    expect(_section(title), findsNothing);
    verifyNever(() => catalog.browseCommunityPlaylists(any(), any()));

    session.setAccount(first);
    await tester.pumpAndSettle();
    expect(find.text('First Community Mix'), findsOneWidget);
    await tester.ensureVisible(_seeAll(title));
    await tester.tap(_seeAll(title));
    await tester.pumpAndSettle();
    expect(find.byType(HomePlaylistList), findsOneWidget);
    await tester.tap(find.text('Load More'));
    await tester.pump();

    session.setAccount(second);
    await tester.pumpAndSettle();
    continuation.complete(_mixPage(['Late Community Mix']));
    await tester.pumpAndSettle();
    expect(find.text('YouTube Music account changed'), findsOneWidget);
    expect(find.text('First Community Mix'), findsNothing);
    expect(find.text('Late Community Mix'), findsNothing);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Second Community Mix'), findsOneWidget);

    session.setAccount(null);
    await tester.pumpAndSettle();
    expect(_section(title), findsNothing);
    expect(find.text('Second Community Mix'), findsNothing);
    expect(_section('Songs to Explore'), findsOneWidget);
  });

  testWidgets(
    'a blocked YouTube source keeps unified and Drive content usable',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(393, 900);
      addTearDown(tester.view.reset);
      const account = YouTubeMusicAccount('Offline Account');
      when(() => catalog.browseMixes(account))
          .thenThrow(const DriveApiFailure('Offline'));
      await mount(tester, account: account);
      expect(find.text('Could not load mixes'), findsOneWidget);
      expect(_section('Recently Played'), findsOneWidget);
      expect(_section('Recently Added'), findsOneWidget);
      expect(find.text('Sign in to YouTube Music'), findsNothing);
      expect(find.text('Reconnect YouTube Music'), findsNothing);

      await tester.tap(_source('Google Drive'));
      await tester.pumpAndSettle();
      expect(find.text('Could not load mixes'), findsNothing);
      expect(_section('Recently Added'), findsOneWidget);
      expect(find.byKey(ValueKey(_youtube.id)), findsNothing);
    },
  );

  testWidgets(
    'the shell preserves playback and Home state and clears the dock',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(393, 852);
      tester.view.padding = const FakeViewPadding(top: 26, bottom: 24);
      tester.view.viewPadding = const FakeViewPadding(top: 26, bottom: 24);
      addTearDown(tester.view.reset);
      const session = YouTubeMusicAccount('Music Listener');
      when(() => catalog.browseMixes(session))
          .thenAnswer((_) async => _mixPage(['One Mix', 'Two Mixes']));
      final updates = StreamController<PlayerStateSnapshot>();
      addTearDown(updates.close);
      final mounted = mount(
        tester,
        shell: true,
        account: session,
        playerUpdates: updates.stream,
      );
      updates.add(
        const PlayerStateSnapshot(
          currentTrack: _playing,
          duration: Duration(seconds: 235),
          position: Duration(seconds: 52),
          queue: [_playing, _drive, _youtube],
          isPlaying: true,
          canSeek: true,
        ),
      );
      final container = await mounted;
      expect(find.bySemanticsLabel('Pause Currently Playing'), findsWidgets);
      await tester.tap(_source('YouTube Music'));
      await tester.pumpAndSettle();

      final scroll = tester
          .widget<CustomScrollView>(
            find
                .descendant(
                  of: find.byType(HomePage),
                  matching: find.byType(CustomScrollView),
                )
                .first,
          )
          .controller!;
      scroll.jumpTo(scroll.position.maxScrollExtent);
      await tester.pumpAndSettle();
      final savedOffset = scroll.offset;
      expect(
        find.descendant(of: find.byType(HomePage), matching: find.text('Home')),
        findsOneWidget,
      );
      expect(find.bySemanticsLabel(RegExp('^Accounts')), findsOneWidget);
      expect(savedOffset, greaterThan(0));
      expect(
        tester.getBottomLeft(find.text('Public Song')).dy,
        lessThan(tester.getTopLeft(find.byType(MiniPlayer)).dy),
      );

      await tester.tap(find.text('Library').hitTestable().last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Home').hitTestable().last);
      await tester.pumpAndSettle();
      expect(scroll.offset, savedOffset);

      final playerTitle = find.descendant(
        of: find.byType(MiniPlayer),
        matching: find.text(_playing.title),
      );
      await tester.tap(playerTitle);
      await tester.pumpAndSettle();
      expect(find.byType(NowPlayingPage), findsOneWidget);
      await tester.tap(find.byIcon(CupertinoIcons.chevron_down).first);
      await tester.pumpAndSettle();
      expect(scroll.offset, savedOffset);

      scroll.jumpTo(8);
      await tester.pumpAndSettle();
      await tester.tap(_source('YouTube Music'));
      await tester.pumpAndSettle();
      expect(scroll.offset, 8);
      await tester.tap(_source('Google Drive'));
      await tester.pumpAndSettle();
      expect(scroll.offset, 0);
      expect(
        container.read(playerStateProvider).value?.position,
        _resumePosition,
      );
      expect(container.read(playerStateProvider).value?.queue, [
        _playing,
        _drive,
        _youtube,
      ]);
      expect(container.read(playerStateProvider).value?.isPlaying, isTrue);
      verifyZeroInteractions(playback);
    },
  );

  testWidgets('Home keeps a valid saved source and a newer user selection', (
    tester,
  ) async {
    final preferences = _Settings();
    final read = Completer<String?>();
    when(preferences.getHomeSource).thenAnswer((_) => read.future);
    when(() => preferences.setHomeSource(any())).thenAnswer((_) async {});
    final container = await mount(tester, settings: preferences);
    expect(container.read(homeSourceProvider), HomeSource.all);
    await tester.tap(_source('YouTube Music'));
    read.complete('drive');
    await tester.pumpAndSettle();
    expect(container.read(homeSourceProvider), HomeSource.youtube);
    verify(() => preferences.setHomeSource('youtube')).called(1);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
    when(preferences.getHomeSource).thenAnswer((_) async => 'youtube');
    final restored = await mount(tester, settings: preferences);
    expect(restored.read(homeSourceProvider), HomeSource.youtube);
    verifyZeroInteractions(playback);
  });

  testWidgets('Home starts and joins Jam with no connected account', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(393, 900);
    addTearDown(tester.view.reset);
    final jam = _HomeJam();
    final updates = ValueNotifier(0);
    addTearDown(updates.dispose);
    var busy = false;
    var joined = false;
    const room = 'abcdefghijklmnopqrstuv';
    var connection = JamConnection.offline;
    String? message = 'The previous Jam ended.';
    when(() => jam.addListener(any())).thenAnswer(
      (call) =>
          updates.addListener(call.positionalArguments.single as VoidCallback),
    );
    when(() => jam.removeListener(any())).thenAnswer(
      (call) => updates.removeListener(
        call.positionalArguments.single as VoidCallback,
      ),
    );
    when(() => jam.busy).thenAnswer((_) => busy);
    when(() => jam.joined).thenAnswer((_) => joined);
    when(() => jam.roomId).thenAnswer((_) => joined ? room : null);
    when(() => jam.activeRoomId).thenAnswer((_) => jam.roomId);
    when(() => jam.message).thenAnswer((_) => message);
    when(() => jam.connection).thenAnswer((_) => connection);
    when(() => jam.controlsPlayback).thenReturn(false);
    when(() => jam.canRetryLocalPlayback).thenReturn(false);
    when(() => jam.canChangePlaybackModes).thenReturn(false);
    when(() => jam.playbackPending(JamAction.play)).thenReturn(false);
    when(() => jam.playbackPending(JamAction.next)).thenReturn(false);
    when(() => jam.locallySuspended).thenReturn(false);
    when(() => jam.seatFree).thenReturn(false);
    final chat = JamChat(send: (_) => true, recover: () {});
    addTearDown(chat.dispose);
    when(() => jam.chat).thenReturn(chat);
    final profiles =
        ValueNotifier<Map<String, ({String name, MusiiProfile? profile})>>({});
    addTearDown(profiles.dispose);
    when(() => jam.profiles).thenReturn(profiles);
    when(() => jam.host).thenReturn(false);
    when(() => jam.previousName()).thenAnswer((_) async => 'Listener');
    final transport = _HomeJamTransport();
    when(() => transport.baseUrl).thenReturn(Uri.parse('https://jam.example'));
    when(() => jam.transport).thenReturn(transport);
    final created = Completer<bool>();
    var createAttempts = 0;
    when(() => jam.create('Listener')).thenAnswer((_) {
      message = null;
      if (++createAttempts == 2) {
        joined = true;
        connection = JamConnection.reconnecting;
        updates.value++;
        return Future.value(true);
      }
      busy = true;
      updates.value++;
      return created.future;
    });
    final secret = List.filled(43, 'A').join();
    when(() => jam.join('Listener', any())).thenAnswer((_) async {
      joined = true;
      connection = JamConnection.reconnecting;
      updates.value++;
      return true;
    });

    await mount(tester, jam: jam, driveConnected: false, history: []);
    await tester.tap(find.text('Start a Jam'));
    await tester.tap(find.text('Start a Jam'), warnIfMissed: false);
    await tester.pumpAndSettle();
    final name = find.byType(CupertinoTextField);
    final create = find.widgetWithText(CupertinoButton, 'Create room');
    expect(name, findsOneWidget);
    expect(
      tester.widget<CupertinoTextField>(name).controller!.text,
      'Listener',
    );
    expect(find.text('The previous Jam ended.'), findsOneWidget);
    expect(
      tester.getCenter(find.text('The previous Jam ended.')).dy,
      lessThan(
        tester.getTopLeft(find.text('Create a room and invite friends.')).dy,
      ),
    );
    await tester.enterText(name, '');
    await tester.pump();
    expect(tester.widget<CupertinoButton>(create).onPressed, isNull);
    await tester.enterText(name, List.filled(25, 'A').join());
    await tester.pump();
    expect(find.text(jamStatusMessage('INVALID_NAME')), findsOneWidget);
    expect(tester.widget<CupertinoButton>(create).onPressed, isNull);
    verifyNever(() => jam.create(any()));
    await tester.enterText(name, 'Listener');
    await tester.pump();
    final createSize = tester.getSize(create);
    expect(
      tester.widget<CupertinoButton>(create).color,
      const Color(0xFFC91C62),
    );
    await tester.tap(create);
    await tester.tap(create);
    await tester.pump(const Duration(milliseconds: 100));
    verify(() => jam.create('Listener')).called(1);
    expect(tester.widget<CupertinoButton>(create).onPressed, isNull);
    expect(
      tester.widget<CupertinoButton>(create).disabledColor,
      const Color(0xFFC91C62),
    );
    expect(tester.getSize(create), createSize);
    busy = false;
    message = 'Creation could not be confirmed.';
    created.complete(false);
    updates.value++;
    await tester.pumpAndSettle();
    expect(find.text(message!), findsWidgets);
    expect(
      tester.widget<CupertinoTextField>(name).controller!.text,
      'Listener',
    );
    await tester.tap(create);
    await tester.pumpAndSettle();
    expect(find.text('Up next'), findsWidgets);
    await tester.tap(find.bySemanticsLabel('Done'));
    await tester.pumpAndSettle();
    joined = false;
    connection = JamConnection.offline;
    updates.value++;
    await tester.pumpAndSettle();

    await tester.tap(find.text('Join a Jam'));
    await tester.pumpAndSettle();
    final join = find.widgetWithText(CupertinoButton, 'Join room');
    final url = find.byType(CupertinoTextField).first;
    expect(find.text('Paste invite link'), findsOneWidget);
    expect(tester.widget<CupertinoButton>(join).onPressed, isNull);
    expect(
      tester.getSemantics(join).flagsCollection.isEnabled,
      Tristate.isFalse,
    );
    expect(
      tester.widget<CupertinoButton>(join).disabledColor,
      const Color(0xFF514162),
    );
    await tester.enterText(url, 'https://other.example/join');
    await tester.pump();
    expect(find.text('Paste a valid Musii Jam invite link.'), findsOneWidget);
    expect(tester.widget<CupertinoButton>(join).onPressed, isNull);
    await tester.enterText(
      url,
      'https://jam.example/join#room=$room&invite=$secret',
    );
    await tester.pump();
    expect(find.text('Paste a valid Musii Jam invite link.'), findsNothing);
    await tester.tap(join);
    await tester.pumpAndSettle();
    final invite =
        verify(() => jam.join('Listener', captureAny())).captured.single
            as JamInvite;
    expect(invite.roomId, room);
    expect(invite.secret, secret);
    await tester.tap(find.bySemanticsLabel('Done'));
    await tester.pumpAndSettle();
    expect(find.text('Reconnecting to Jam…'), findsOneWidget);
    await tester.tap(find.text('Open Jam'));
    await tester.pumpAndSettle();
    expect(find.text('Up next'), findsWidgets);
    await tester.tap(find.bySemanticsLabel('Done'));
    await tester.pumpAndSettle();
    joined = false;
    connection = JamConnection.offline;
    updates.value++;
    await tester.pumpAndSettle();
    expect(find.text('Start a Jam'), findsOneWidget);
    expect(find.text('Join a Jam'), findsOneWidget);
    verifyNever(jam.leave);
  });

  for (final (width, scale, brightness) in [
    (393.0, 1.0, Brightness.light),
    (320.0, 2.2, Brightness.dark),
  ]) {
    testWidgets('Active Jam follows room activity at width $width', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 1000);
      addTearDown(tester.view.reset);
      final semantics = tester.ensureSemantics();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);

      final jam = _HomeJam();
      var chatTime = DateTime.now().millisecondsSinceEpoch;
      final photos = JamMedia(
        transport: _HomeJamTransport(),
        access: () => null,
        serverTime: () => chatTime,
        recover: () {},
        revoked: () {},
      );
      final chat = JamChat(
        send: (_) => true,
        recover: () {},
        serverTime: () => chatTime,
      );
      final updates = ValueNotifier(0);
      final profiles =
          ValueNotifier<Map<String, ({String name, MusiiProfile? profile})>>(
            {},
          );
      final player = StreamController<PlayerStateSnapshot>();
      addTearDown(chat.dispose);
      addTearDown(photos.dispose);
      addTearDown(updates.dispose);
      addTearDown(profiles.dispose);
      addTearDown(player.close);
      String? roomId = 'room-one';
      String? localEntryId;
      JamSnapshot? snapshot;
      var serverNow = 0;
      var isHost = true;
      var connection = JamConnection.connecting;

      when(() => jam.addListener(any())).thenAnswer(
        (call) => updates.addListener(
          call.positionalArguments.single as VoidCallback,
        ),
      );
      when(() => jam.removeListener(any())).thenAnswer(
        (call) => updates.removeListener(
          call.positionalArguments.single as VoidCallback,
        ),
      );
      when(() => jam.roomId).thenAnswer((_) => roomId);
      when(() => jam.activeRoomId).thenAnswer((_) => roomId);
      when(() => jam.joined).thenAnswer((_) => roomId != null);
      when(() => jam.busy).thenReturn(false);
      when(() => jam.host).thenAnswer((_) => isHost);
      when(() => jam.connection).thenAnswer((_) => connection);
      when(() => jam.snapshot).thenAnswer((_) => snapshot);
      when(() => jam.playbackAnchor)
          .thenAnswer((_) => snapshot?.anchorAt(serverNow));
      when(() => jam.localPlaybackEntryId).thenAnswer((_) => localEntryId);
      when(() => jam.chat).thenReturn(chat);
      when(() => jam.photos).thenReturn(photos);
      when(() => jam.profiles).thenReturn(profiles);
      when(() => jam.controlsPlayback).thenReturn(false);
      when(() => jam.canRetryLocalPlayback).thenReturn(false);
      when(() => jam.canChangePlaybackModes).thenReturn(false);
      when(() => jam.guestControls).thenReturn(false);
      when(() => jam.locallySuspended).thenReturn(false);
      when(() => jam.seatFree).thenReturn(false);
      when(() => jam.playbackPending(any())).thenReturn(false);
      when(() => jam.previousName()).thenAnswer((_) async => 'Listener');

      JamJson song(String id, String title, {String? video, String? artist}) =>
          {
            'entryId': id,
            'videoId': video ?? 'recording01',
            'title': title,
            'artist': artist,
            'durationMs': 235000,
          };
      JamJson anchor(
        JamJson song, {
        bool playing = true,
        int effectiveAt = 0,
      }) => {
        'transitionId': '${song['entryId']}-$effectiveAt-$playing',
        'entryId': song['entryId'],
        'videoId': song['videoId'],
        'positionMs': 0,
        'effectiveAtServerMs': effectiveAt,
        'durationMs': song['durationMs'],
        'playing': playing,
      };
      void publish({
        JamJson? current,
        JamJson? active,
        JamJson? pending,
        List<JamJson> queue = const [],
        int members = 1,
      }) {
        snapshot = JamSnapshot.fromJson({
          'clockEpoch': roomId,
          'revision': updates.value + 1,
          'playbackRevision': updates.value + 1,
          'currentTrack': current,
          'active': active,
          'pending': pending,
          'queue': queue,
          'members': [
            for (var index = 0; index < members; index++)
              {
                'memberId': index == 0 ? 'self' : 'guest-$index',
                'displayName': index == 0 ? 'Listener' : 'Guest $index',
                'role': isHost == (index == 0) ? 'host' : 'guest',
                'connected': true,
              },
          ],
        });
        updates.value++;
      }

      void ready({int highWater = 0}) {
        chat.receive({
          'type': 'chat_replay',
          'complete': true,
          'highWater': highWater,
        });
      }

      void receive(int sequence, String body, {bool own = false}) {
        chat.receive({
          'type': 'chat_message',
          'message': {
            'senderId': own ? 'self' : 'guest-1',
            'senderName': own ? 'Listener' : 'Alex',
            'sequence': sequence,
            'clientId': 'chat-$sequence',
            'acceptedAt': chatTime,
            'body': body,
          },
        });
      }

      Finder cardText(String label) => find.descendant(
        of: find.byType(HomeJamCard),
        matching: find.text(label),
      );
      Finder chatButton() => find.bySemanticsLabel(RegExp(r'^Open Jam chat\.'));

      chat.start('self');
      await mount(
        tester,
        jam: jam,
        shell: scale == 1,
        driveConnected: false,
        history: [],
        playerUpdates: player.stream,
        brightness: brightness,
        textScale: scale,
        reduceMotion: scale != 1,
      );
      expect(cardText('Connecting to Jam…'), findsOneWidget);
      expect(cardText('Loading song…'), findsNWidgets(2));
      expect(cardText('Loading chat…'), findsOneWidget);

      connection = JamConnection.connected;
      chat.connect(supported: true);
      ready();
      publish();
      await tester.pump();
      expect(cardText('Hosting · 1 listening'), findsOneWidget);
      expect(cardText('Nothing playing'), findsOneWidget);
      expect(cardText('No songs queued'), findsOneWidget);
      expect(cardText('No messages yet'), findsOneWidget);
      expect(tester.getSize(chatButton()).height, greaterThanOrEqualTo(44));

      final longTitle = '🎵 ${List.filled(24, 'صوت موسيقى').join(' ')}';
      final longArtist = List.filled(24, 'A very long artist').join(', ');
      final current = song(
        'current',
        longTitle,
        video: _playing.youtubeVideoId,
        artist: longArtist,
      );
      final next = song('next', 'Next song');
      final scheduled = song('scheduled', 'Scheduled song');
      localEntryId = 'current';
      publish(
        current: current,
        active: anchor(current),
        queue: [next, scheduled],
      );
      player.add(
        const PlayerStateSnapshot(currentTrack: _playing, isPlaying: true),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(cardText('Next song'), findsOneWidget);
      expect(find.bySemanticsLabel('Playing on this device'), findsOneWidget);
      if (scale == 1) expect(find.byType(MiniPlayer), findsOneWidget);
      final playingLabel = find.bySemanticsLabel('Playing on this device');
      expect(
        find.ancestor(
          of: playingLabel,
          matching: find.descendant(
            of: find.byType(HomeJamCard),
            matching: find.byType(Transform),
          ),
        ),
        scale == 1 ? findsOneWidget : findsNothing,
      );
      for (final text in [longTitle, longArtist]) {
        expect(
          tester
              .renderObject<RenderParagraph>(cardText(text))
              .didExceedMaxLines,
          isTrue,
        );
      }

      player.add(
        const PlayerStateSnapshot(
          currentTrack: _playing,
          isPlaying: true,
          isBuffering: true,
        ),
      );
      await tester.pump();
      await tester.pump();
      expect(cardText('Buffering…'), findsOneWidget);
      expect(find.bySemanticsLabel('Playing on this device'), findsNothing);

      player.add(
        const PlayerStateSnapshot(currentTrack: _playing, isPlaying: true),
      );
      await tester.pump();
      await tester.pump();
      expect(find.bySemanticsLabel('Playing on this device'), findsOneWidget);

      publish(
        current: current,
        active: anchor(current, playing: false),
        queue: [scheduled, next],
      );
      player.add(const PlayerStateSnapshot(currentTrack: _playing));
      await tester.pump();
      expect(cardText('Paused'), findsOneWidget);
      expect(cardText(longTitle), findsOneWidget);
      expect(cardText('Scheduled song'), findsOneWidget);

      final transition = anchor(scheduled, effectiveAt: 100);
      publish(
        current: current,
        active: anchor(current),
        pending: transition,
        queue: [next, scheduled],
        members: 3,
      );
      await tester.pump();
      expect(cardText('Scheduled song'), findsOneWidget);
      expect(cardText('Next song'), findsNothing);
      serverNow = 100;
      updates.value++;
      await tester.pump();
      expect(cardText('Scheduled song'), findsOneWidget);
      expect(cardText('Next song'), findsOneWidget);
      expect(cardText(longTitle), findsNothing);

      isHost = false;
      publish(current: scheduled, active: transition, members: 2);
      await tester.pump();
      final initialHeight = tester.getSize(find.byType(HomeJamCard)).height;
      profiles.value = {
        'guest-1': (name: List.filled(28, 'Alex').join(' '), profile: null),
      };
      final longMessage = List.filled(30, 'هذا مقطع رائع 🎶').join(' ');
      final originalMessage = 'مرحبا\n\t$longMessage';
      for (var sequence = 1; sequence <= 100; sequence++) {
        receive(
          sequence,
          sequence == 100 ? originalMessage : 'Message $sequence',
        );
      }
      await tester.pump();
      expect(cardText('Joined · 2 listening'), findsOneWidget);
      expect(cardText('99+'), findsOneWidget);
      expect(chat.unreadCount, 100);
      final preview = cardText('مرحبا $longMessage');
      expect(preview, findsOneWidget);
      expect(
        tester.renderObject<RenderParagraph>(preview).didExceedMaxLines,
        isTrue,
      );
      expect(tester.widget<Text>(preview).maxLines, 1);
      expect(tester.widget<Text>(preview).textDirection, TextDirection.rtl);
      expect(
        tester.getSize(find.byType(HomeJamCard)).height,
        closeTo(initialHeight, 1),
      );
      final avatar = tester.widget<MusiiAvatar>(
        find.descendant(of: chatButton(), matching: find.byType(MusiiAvatar)),
      );
      expect(avatar.displayName, startsWith('Alex Alex'));
      expect(avatar.image, isNull);
      expect(cardText('A'), findsOneWidget);
      final name = cardText('${avatar.displayName}:');
      expect(
        tester.renderObject<RenderParagraph>(name).didExceedMaxLines,
        isTrue,
      );

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      connection = JamConnection.reconnecting;
      chat.disconnect();
      updates.value++;
      await tester.pump();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      expect(cardText('Reconnecting to Jam…'), findsOneWidget);
      expect(cardText('Scheduled song'), findsOneWidget);
      expect(preview, findsOneWidget);
      expect(cardText('99+'), findsOneWidget);

      connection = JamConnection.connected;
      chat.connect(supported: true);
      ready(highWater: 100);
      profiles.value = {'guest-1': (name: 'Maya', profile: null)};
      updates.value++;
      await tester.pumpAndSettle();
      expect(cardText('Maya:'), findsOneWidget);
      expect(cardText('Reconnecting to Jam…'), findsNothing);
      expect(preview, findsOneWidget);

      await tester.tap(chatButton());
      await tester.tap(chatButton(), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(find.text('Room chat'), findsOneWidget);
      expect(find.text(originalMessage), findsOneWidget);
      expect(chat.unreadCount, 0);
      await tester.tap(find.bySemanticsLabel('Close chat'));
      await tester.pumpAndSettle();
      expect(find.text('Room chat'), findsNothing);
      expect(cardText('99+'), findsNothing);
      receive(101, 'My message', own: true);
      await tester.pump();
      expect(cardText('My message'), findsOneWidget);
      expect(chat.unreadCount, 0);

      chatTime += const Duration(minutes: 15).inMilliseconds;
      chat.refreshExpiry();
      await tester.pump();
      expect(cardText('No messages yet'), findsOneWidget);
      expect(chat.messageAt(99).body, originalMessage);

      chat.reset();
      roomId = 'room-two';
      chat.start('self');
      chat.connect(supported: true);
      ready();
      publish();
      await tester.pumpAndSettle();
      expect(cardText('My message'), findsNothing);
      expect(cardText('Scheduled song'), findsNothing);
      expect(cardText('No messages yet'), findsOneWidget);
      await tester.tap(cardText('Open Jam'));
      await tester.tap(cardText('Open Jam'), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('Done'), findsOneWidget);

      chat.reset();
      roomId = null;
      snapshot = null;
      connection = JamConnection.offline;
      updates.value++;
      await tester.pumpAndSettle();
      expect(cardText('Start a Jam'), findsOneWidget);
      expect(cardText('Join a Jam'), findsOneWidget);
      expect(find.bySemanticsLabel('Done'), findsNothing);
      semantics.dispose();
      expect(tester.takeException(), isNull);
      verifyNever(() => jam.create(any()));
      verifyNever(() => jam.join(any(), any()));
    });
  }

  testWidgets(
    'Jam setup retains drafts and validates pasted and incoming links',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(393, 852);
      addTearDown(tester.view.reset);
      final jam = _HomeJam();
      final transport = _HomeJamTransport();
      when(() => transport.baseUrl)
          .thenReturn(Uri.parse('https://jam.example'));
      when(() => jam.transport).thenReturn(transport);
      when(() => jam.busy).thenReturn(false);
      when(() => jam.joined).thenReturn(false);
      when(() => jam.previousName()).thenAnswer((_) async => 'Listener');
      when(() => jam.message).thenReturn(jamStatusMessage('INVITE_EXPIRED'));
      when(() => jam.join(any(), any())).thenAnswer((_) async => false);

      const room = 'abcdefghijklmnopqrstuv';
      final secret = List.filled(43, 'A').join();
      final inviteUrl = 'https://jam.example/join#room=$room&invite=$secret';
      var clipboardReads = 0;
      String? clipboardText;
      var clipboardDenied = false;
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method != 'Clipboard.getData') return null;
        clipboardReads++;
        if (clipboardDenied) throw PlatformException(code: 'denied');
        return clipboardText == null ? null : {'text': clipboardText};
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
      );

      await mount(tester, jam: jam, driveConnected: false, history: []);
      final start = find.text('Start');
      final join = find.text('Join');
      final close = find.bySemanticsLabel('Close Jam setup');
      final invite = find.byType(CupertinoTextField).first;
      final name = find.byType(CupertinoTextField).last;
      final submit = find.widgetWithText(CupertinoButton, 'Join room');
      String fieldValue(Finder finder) =>
          tester.widget<CupertinoTextField>(finder).controller!.text;

      await tester.tap(find.text('Join a Jam'));
      await tester.pumpAndSettle();
      expect(
        tester
            .getSemantics(find.bySemanticsLabel('Join'))
            .flagsCollection
            .isSelected,
        Tristate.isTrue,
      );
      expect(find.bySemanticsLabel(RegExp('Invite link')), findsOneWidget);
      expect(find.bySemanticsLabel('Display name'), findsOneWidget);
      expect(clipboardReads, 0);
      await tester.enterText(name, 'Maya');
      await tester.enterText(invite, inviteUrl);
      await tester.tap(start);
      await tester.pumpAndSettle();
      expect(fieldValue(name), 'Maya');
      await tester.tap(join);
      await tester.pumpAndSettle();
      expect(fieldValue(name), 'Maya');
      expect(fieldValue(invite), inviteUrl);
      verifyNever(() => jam.create(any()));
      verifyNever(() => jam.join(any(), any()));

      await tester.tap(find.text('Paste'));
      await tester.pumpAndSettle();
      expect(clipboardReads, 1);
      expect(fieldValue(invite), inviteUrl);
      expect(
        find.text('Could not paste a link. Enter it manually.'),
        findsOneWidget,
      );
      clipboardDenied = true;
      await tester.tap(find.text('Paste'));
      await tester.pumpAndSettle();
      expect(clipboardReads, 2);
      expect(fieldValue(invite), inviteUrl);
      clipboardDenied = false;
      clipboardText = 'invalid invite';
      await tester.tap(find.text('Paste'));
      await tester.pumpAndSettle();
      expect(find.text('Paste a valid Musii Jam invite link.'), findsOneWidget);
      expect(tester.widget<CupertinoButton>(submit).onPressed, isNull);
      clipboardText = ' $inviteUrl ';
      await tester.tap(find.text('Paste'));
      await tester.pumpAndSettle();
      expect(fieldValue(invite), inviteUrl);
      expect(tester.widget<CupertinoButton>(submit).onPressed, isNotNull);
      await tester.tap(submit);
      await tester.pumpAndSettle();
      verify(() => jam.join('Maya', any())).called(1);
      final expired = find.text(jamStatusMessage('INVITE_EXPIRED'));
      expect(expired, findsNWidgets(2));
      await tester.tap(start);
      await tester.pumpAndSettle();
      expect(expired, findsOneWidget);
      await tester.tap(join);
      await tester.pumpAndSettle();
      expect(fieldValue(invite), inviteUrl);
      await tester.enterText(invite, '');
      await tester.pumpAndSettle();
      expect(expired, findsOneWidget);
      await tester.tap(close);
      await tester.pumpAndSettle();

      unawaited(
        openIncomingJam(
          tester.element(find.byType(HomePage)),
          jam,
          JamInvite(room, secret),
        ),
      );
      await tester.pumpAndSettle();
      expect(fieldValue(invite), inviteUrl);
      expect(fieldValue(name), 'Listener');
      await tester.tap(start);
      await tester.pumpAndSettle();
      await tester.tap(join);
      await tester.pumpAndSettle();
      expect(fieldValue(invite), inviteUrl);
      await tester.tap(submit);
      await tester.pumpAndSettle();
      final prefilled =
          verify(() => jam.join('Listener', captureAny())).captured.single
              as JamInvite;
      expect((prefilled.roomId, prefilled.secret), (room, secret));
      final pending = Completer<bool>();
      when(() => jam.join('Listener', any())).thenAnswer((_) => pending.future);
      await tester.tap(submit);
      await tester.pump();
      expect(tester.widget<CupertinoButton>(submit).onPressed, isNull);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      pending.complete(false);
      await tester.pump();
      expect(close, findsNothing);
      expect(find.text('Musii Jam'), findsOneWidget);
    },
  );

  testWidgets('Jam setup scrolls above the keyboard with large text', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 568);
    tester.view.padding = const FakeViewPadding(top: 24, bottom: 20);
    tester.view.viewPadding = const FakeViewPadding(top: 24, bottom: 20);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(highContrast: true);
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final jam = _HomeJam();
    final transport = _HomeJamTransport();
    when(() => transport.baseUrl).thenReturn(Uri.parse('https://jam.example'));
    when(() => jam.transport).thenReturn(transport);
    when(() => jam.busy).thenReturn(false);
    when(() => jam.joined).thenReturn(false);
    when(() => jam.previousName()).thenAnswer((_) async => '');

    await tester.pumpWidget(
      CupertinoApp(
        home: Builder(
          builder: (context) => CupertinoPageScaffold(
            child: Center(
              child: CupertinoButton(
                onPressed: () => showJamSheet(context, jam),
                child: const Text('Show setup'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Show setup'));
    await tester.pumpAndSettle();
    final close = find.bySemanticsLabel('Close Jam setup');
    final invite = find.byType(CupertinoTextField).first;
    final name = find.byType(CupertinoTextField).last;
    final action = find.widgetWithText(CupertinoButton, 'Join room');
    expect(tester.getTopLeft(close).dy, greaterThanOrEqualTo(24));
    expect(find.byType(BackdropFilter), findsNothing);
    expect(tester.testTextInput.isVisible, isFalse);
    final inviteLabel = find.text('Invite link');
    await tester.ensureVisible(inviteLabel);
    await tester.pumpAndSettle();
    await tester.tap(inviteLabel);
    await tester.pump();
    expect(tester.testTextInput.isVisible, isTrue);
    tester.view.padding = const FakeViewPadding(top: 24);
    tester.view.viewInsets = const FakeViewPadding(bottom: 270);
    await tester.pumpAndSettle();
    final secret = List.filled(43, 'A').join();
    await tester.enterText(
      invite,
      'https://jam.example/join#room=abcdefghijklmnopqrstuv&invite=$secret',
    );
    await tester.testTextInput.receiveAction(TextInputAction.next);
    await tester.pumpAndSettle();
    expect(tester.widget<CupertinoTextField>(name).focusNode!.hasFocus, isTrue);
    await tester.enterText(name, 'Long display name');
    await tester.ensureVisible(action);
    await tester.pumpAndSettle();
    expect(tester.getBottomRight(action).dy, lessThanOrEqualTo(568 - 270));
    expect(tester.getSize(action).height, greaterThanOrEqualTo(44));
    expect(tester.widget<CupertinoButton>(action).onPressed, isNotNull);
    expect(tester.takeException(), isNull);
  });

  for (final (width, scale, brightness) in [
    (393.0, 1.0, Brightness.dark),
    (320.0, 2.0, Brightness.light),
  ]) {
    testWidgets(
      'Home adapts at ${width.toInt()} dp and ${scale}x in ${brightness.name}',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(width, 852);
        tester.view.padding = const FakeViewPadding(top: 26, bottom: 24);
        tester.view.viewPadding = const FakeViewPadding(top: 26, bottom: 24);
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        const account = YouTubeMusicAccount('An account name that truncates');
        when(() => catalog.browseMixes(account)).thenAnswer(
          (_) async => _mixPage([
            'First really long playlist title',
            'Second very long playlist title',
          ]),
        );
        await mount(tester, account: account, brightness: brightness);
        for (final name in ['All Music', 'Google Drive', 'YouTube Music']) {
          expect(
            tester.getSize(_source(name)).height,
            greaterThanOrEqualTo(44),
          );
        }
        await tester.ensureVisible(_source('YouTube Music'));
        await tester.tap(_source('YouTube Music'));
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.text('First really long playlist title'),
          140,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('First really long playlist title'), findsOneWidget);
        expect(find.text('Second very long playlist title'), findsOneWidget);
        expect(_seeAll('Mixes for You'), findsOneWidget);
      },
    );
  }
}

class _NoLyrics extends InlineLyricsNotifier {
  @override
  bool build() => false;
}
