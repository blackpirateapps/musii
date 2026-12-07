import 'dart:async';
import 'dart:ui' show Tristate;

import 'package:flutter/cupertino.dart';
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
import 'package:musii/features/jam/data/jam_transport.dart';
import 'package:musii/features/jam/domain/jam_protocol.dart';
import 'package:musii/features/jam/presentation/jam_providers.dart';
import 'package:musii/features/last_fm/presentation/providers/last_fm_providers.dart';
import 'package:musii/features/library/domain/entities/music_entities.dart';
import 'package:musii/features/library/presentation/pages/home_page.dart';
import 'package:musii/features/library/presentation/providers/home_feed_provider.dart';
import 'package:musii/features/settings/data/repositories/settings_repository_impl.dart';
import 'package:musii/features/library/presentation/widgets/home_artwork_card.dart';
import 'package:musii/features/library/presentation/widgets/home_sections.dart';
import 'package:musii/features/library/presentation/widgets/song_row.dart';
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
  });

  setUp(() {
    catalog = _Catalog();
    playback = _Playback();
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
            ? CupertinoApp.router(routerConfig: appRouter, theme: theme)
            : CupertinoApp(theme: theme, home: const HomePage()),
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
      tester.view.physicalSize = const Size(393, 1000);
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
      expect(find.text('First Mix'), findsOneWidget);
      expect(find.text('Your Library'), findsOneWidget);
      expect(_seeAll('Mixes for You'), findsNothing);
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
      expect(find.text('Second Mix'), findsNothing);
      expect(find.text('Third Mix'), findsNothing);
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
    var connection = JamConnection.offline;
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
    when(() => jam.connection).thenAnswer((_) => connection);
    when(() => jam.controlsPlayback).thenReturn(false);
    when(() => jam.playbackPending(JamAction.play)).thenReturn(false);
    when(() => jam.playbackPending(JamAction.next)).thenReturn(false);
    when(() => jam.locallySuspended).thenReturn(false);
    when(() => jam.seatFree).thenReturn(false);
    final chat = JamChat(send: (_) => true, recover: () {});
    addTearDown(chat.dispose);
    when(() => jam.chat).thenReturn(chat);
    when(() => jam.host).thenReturn(false);
    when(() => jam.previousName()).thenAnswer((_) async => 'Listener');
    final transport = _HomeJamTransport();
    when(() => transport.baseUrl).thenReturn(Uri.parse('https://jam.example'));
    when(() => jam.transport).thenReturn(transport);
    final created = Completer<bool>();
    when(() => jam.create('Listener')).thenAnswer((_) {
      busy = true;
      updates.value++;
      return created.future;
    });
    const room = 'abcdefghijklmnopqrstuv';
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
    expect(find.byType(CupertinoTextField), findsOneWidget);
    await tester.tap(find.text('Create room'));
    await tester.pump(const Duration(milliseconds: 100));
    verify(() => jam.create('Listener')).called(1);
    expect(find.text('Create room'), findsNothing);
    busy = false;
    created.complete(false);
    updates.value++;
    await tester.pumpAndSettle();
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Join a Jam'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(CupertinoTextField, 'Jam invite link'),
      'https://jam.example/join#room=$room&invite=$secret',
    );
    await tester.tap(find.text('Join room'));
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
    expect(find.text('Up next'), findsOneWidget);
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
        expect(find.text('Second very long playlist title'), findsNothing);
        expect(_seeAll('Mixes for You'), findsOneWidget);
      },
    );
  }
}

class _NoLyrics extends InlineLyricsNotifier {
  @override
  bool build() => false;
}
