import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:musii/app/bootstrap/providers.dart';
import 'package:musii/features/library/domain/entities/music_entities.dart';
import 'package:musii/features/lyrics/domain/entities/lyric_model.dart';
import 'package:musii/features/lyrics/domain/services/lrc_parser.dart';
import 'package:musii/features/lyrics/presentation/pages/lyrics_sheet.dart';
import 'package:musii/features/lyrics/presentation/widgets/lyric_line_widget.dart';
import 'package:musii/features/lyrics/presentation/widgets/lyrics_artwork_backdrop.dart';
import 'package:musii/features/lyrics/presentation/widgets/word_synced_lyric_text.dart';
import 'package:musii/features/playback/domain/entities/playback_repository.dart';
import 'package:musii/features/playback/domain/entities/playback_state.dart';
import 'package:musii/features/playback/presentation/widgets/now_playing_inline_lyrics.dart';
import 'package:musii/features/playlists/domain/entities/playlist_entities.dart';

class _EnabledInlineLyrics extends InlineLyricsNotifier {
  @override
  bool build() => true;
}

class FakePlaybackRepository implements PlaybackRepository {
  Duration? lastSeekPosition;

  @override
  PlayerStateSnapshot get currentState => const PlayerStateSnapshot();

  @override
  Stream<PlayerStateSnapshot> watchPlayerState() => const Stream.empty();

  @override
  Future<void> seek(Duration position) async {
    lastSeekPosition = position;
  }

  @override
  Future<void> playCollection(
    List<Track> tracks, {
    required int startIndex,
    required bool shuffle,
  }) async {}

  @override
  Future<void> playTrack(
    Track track, {
    List<Track>? queue,
    int? queueIndex,
    Duration initialPosition = Duration.zero,
  }) async {}

  @override
  Future<void> playAlbum(
    Album album,
    List<Track> tracks, {
    int startIndex = 0,
  }) async {}

  @override
  Future<void> playPlaylist(
    Playlist playlist,
    List<Track> tracks, {
    int startIndex = 0,
  }) async {}

  @override
  Future<void> pause() async {}

  @override
  Future<void> resume() async {}

  @override
  Future<void> skipToNext() async {}

  @override
  Future<void> skipToPrevious() async {}

  @override
  Future<void> toggleShuffle() async {}

  @override
  Future<void> cycleRepeatMode() async {}

  @override
  Future<void> playNext(Track track) async {}

  @override
  Future<void> moveQueueItemNext(String queueItemId) async {}

  @override
  Future<void> playLast(Track track) async {}

  @override
  Future<void> addTracksToQueue(
    List<Track> tracks, {
    bool next = false,
  }) async {}

  @override
  Future<void> reorderQueue(int oldIndex, int newIndex) async {}

  @override
  Future<void> moveQueueItem(String queueItemId, int destinationIndex) async {}

  @override
  Future<void> removeFromQueue(int index) async {}

  @override
  Future<void> removeQueueItem(String queueItemId) async {}

  @override
  Future<void> clearQueue() async {}

  @override
  Future<void> clearUpNext() async {}

  @override
  Future<void> skipToQueueItem(int index) async {}

  @override
  Future<void> skipToQueueItemById(String queueItemId) async {}

  @override
  Future<void> restoreSavedState() async {}
}

void main() {
  const testTrack = Track(
    id: 'track_1',
    driveFileId: 'drive_1',
    sourceId: 'source_1',
    title: 'Stay With Me',
    normalizedTitle: 'stay with me',
    artistName: 'Miki Matsubara',
  );

  const testLyrics = TrackLyrics(
    id: 'lyric_1',
    trackId: 'track_1',
    source: LyricSource.embeddedSynced,
    isSynchronized: true,
    lines: [
      LyricLine(timestampMs: 0, text: 'First intro line', sequence: 0),
      LyricLine(timestampMs: 5000, text: 'Stay with me...', sequence: 1),
      LyricLine(
        timestampMs: 10000,
        text: 'Mayonaka no door o tataki',
        sequence: 2,
      ),
      LyricLine(timestampMs: 15000, text: 'Kaeranaide to naita', sequence: 3),
      LyricLine(
        timestampMs: 20000,
        text: 'Ano kisetsu ga ima me no mae',
        sequence: 4,
      ),
      LyricLine(
        timestampMs: 25000,
        text: 'Stay with me... chorus end',
        sequence: 5,
      ),
    ],
  );

  test(
    'artwork palette ignores transparent pixels and preserves grayscale',
    () {
      final transparent = ByteData(4)..setUint32(0, 0xff000000);
      expect(LyricsArtworkPalette.fromPixels(transparent), isNull);
      final gray = ByteData(4)..setUint32(0, 0xa0a0a0ff);
      final palette = LyricsArtworkPalette.fromPixels(gray)!;
      for (final color in [palette.base, palette.midtone, palette.accent]) {
        expect(color.r, color.g);
        expect(color.g, color.b);
      }
      final red = ByteData(4)..setUint32(0, 0xf02020ff);
      expect(
        LyricsArtworkPalette.fromPixels(red)?.accent.r,
        greaterThan(palette.accent.r),
      );
    },
  );

  testWidgets(
    'source menu keeps selection for the playing item and ignores stale results',
    (tester) async {
      final player = StreamController<PlayerStateSnapshot>.broadcast();
      addTearDown(player.close);
      final lateLrclib = Completer<TrackLyrics?>();
      final lrclib = Completer<TrackLyrics?>();
      final netease = Completer<TrackLyrics?>();
      var lrclibCalls = 0;
      final nextTrack = testTrack.copyWith(
        id: 'track_2',
        title: 'Another song',
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            inlineLyricsEnabledProvider.overrideWith(_EnabledInlineLyrics.new),
            trackLyricsProvider.overrideWith(
              (ref, id) => Stream.value(testLyrics),
            ),
            playerStateProvider.overrideWith((ref) => player.stream),
            onlineLyricsProvider.overrideWith((ref, request) {
              if (request.source == LyricSource.lrclib) {
                return (++lrclibCalls == 1 ? lateLrclib : lrclib).future;
              }
              return netease.future;
            }),
          ],
          child: CupertinoApp(
            home: Consumer(
              builder: (context, ref, child) {
                ref.watch(playerStateProvider);
                return Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const NowPlayingInlineLyrics(track: testTrack),
                    CupertinoButton(
                      onPressed: () => showLyricsSheet(
                        context,
                        testTrack,
                        followPlayback: true,
                      ),
                      child: const Text('Open lyrics'),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      );
      player.add(
        const PlayerStateSnapshot(
          currentTrack: testTrack,
          position: Duration(seconds: 12),
        ),
      );
      await tester.pump();

      final pill = find.byKey(const ValueKey('lyrics-source-button'));
      final menu = find.text('Lyrics Source');
      Future<void> settleRoute() async {
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        await tester.pump();
      }

      Future<void> choose(String label) async {
        await tester.tap(pill);
        await settleRoute();
        expect(menu, findsOneWidget);
        await tester.tap(find.text(label).last);
        await settleRoute();
      }

      await tester.tap(find.text('Open lyrics'));
      await settleRoute();
      expect(
        find.descendant(of: pill, matching: find.text('Automatic')),
        findsOneWidget,
      );
      await tester.tap(pill);
      await settleRoute();
      await tester.binding.handlePopRoute();
      await settleRoute();
      expect(menu, findsNothing);
      expect(pill, findsOneWidget);

      await choose('LRCLIB');
      expect(find.text('First intro line'), findsNothing);
      await choose('NetEase');
      await choose('LRCLIB');
      netease.complete(
        const TrackLyrics(
          id: 'late-netease',
          trackId: 'track_1',
          source: LyricSource.netease,
          isSynchronized: false,
          rawText: 'Stale NetEase lyrics',
        ),
      );
      lateLrclib.complete(
        const TrackLyrics(
          id: 'late-lrclib',
          trackId: 'track_1',
          source: LyricSource.lrclib,
          isSynchronized: false,
          rawText: 'Stale LRCLIB lyrics',
        ),
      );
      await tester.pump();
      expect(find.text('Stale NetEase lyrics'), findsNothing);
      expect(find.text('Stale LRCLIB lyrics'), findsNothing);

      lrclib.complete(
        const TrackLyrics(
          id: 'current-lrclib',
          trackId: 'track_1',
          source: LyricSource.lrclib,
          isSynchronized: true,
          lines: [
            LyricLine(timestampMs: 1000, text: 'Earlier'),
            LyricLine(timestampMs: 11000, text: 'Current provider lyric'),
          ],
        ),
      );
      await settleRoute();
      expect(
        tester
            .widgetList<LyricLineWidget>(
              find.descendant(
                of: find.byType(LyricsSheet),
                matching: find.byType(LyricLineWidget),
              ),
            )
            .singleWhere((row) => row.isActive)
            .line
            .text,
        'Current provider lyric',
      );

      await tester.tap(find.byIcon(CupertinoIcons.xmark));
      await tester.pumpAndSettle();
      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget is Semantics &&
              widget.properties.label ==
                  'Current lyric: Current provider lyric',
        ),
        findsOneWidget,
      );
      await tester.tap(find.text('Open lyrics'));
      await settleRoute();
      expect(
        find.descendant(of: pill, matching: find.text('LRCLIB')),
        findsOneWidget,
      );

      await tester.tap(find.byIcon(CupertinoIcons.xmark));
      await tester.pumpAndSettle();
      player.add(PlayerStateSnapshot(currentTrack: nextTrack));
      await settleRoute();
      player.add(const PlayerStateSnapshot(currentTrack: testTrack));
      await settleRoute();
      await tester.tap(find.text('Open lyrics'));
      await settleRoute();
      expect(
        find.descendant(of: pill, matching: find.text('Automatic')),
        findsOneWidget,
      );

      player.add(PlayerStateSnapshot(currentTrack: nextTrack));
      await settleRoute();
      expect(find.text('Another song'), findsOneWidget);
      expect(
        find.descendant(of: pill, matching: find.text('Automatic')),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'LyricsSheet displays synchronized lyrics and highlights active line',
    (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            trackLyricsProvider('track_1')
                .overrideWith((ref) => Stream.value(testLyrics)),
            playerStateProvider.overrideWith(
              (ref) => Stream.value(
                const PlayerStateSnapshot(
                  currentTrack: testTrack,
                  position: Duration(milliseconds: 6000),
                ),
              ),
            ),
          ],
          child: const CupertinoApp(home: LyricsSheet(track: testTrack)),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('Lyrics'), findsOneWidget);
      expect(find.text('Stay With Me'), findsOneWidget);
      expect(find.text('First intro line'), findsOneWidget);
      expect(find.text('Stay with me...'), findsOneWidget);
      expect(find.text('Mayonaka no door o tataki'), findsOneWidget);

      final rowFinder = find.byType(LyricLineWidget);
      expect(rowFinder, findsWidgets);

      // Verify line 1 is active
      final activeRow = tester.widget<LyricLineWidget>(rowFinder.at(1));
      expect(activeRow.isActive, isTrue);

      final inactiveRow = tester.widget<LyricLineWidget>(rowFinder.at(0));
      expect(inactiveRow.isActive, isFalse);
    },
  );

  testWidgets(
    'LyricsSheet initial positioning renders the active line when opened mid-playback',
    (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            trackLyricsProvider('track_1')
                .overrideWith((ref) => Stream.value(testLyrics)),
            playerStateProvider.overrideWith(
              (ref) => Stream.value(
                const PlayerStateSnapshot(
                  currentTrack: testTrack,
                  position: Duration(milliseconds: 21000),
                ),
              ),
            ),
          ],
          child: const CupertinoApp(home: LyricsSheet(track: testTrack)),
        ),
      );

      await tester.pumpAndSettle();

      final rowFinder = find.byType(LyricLineWidget);
      expect(rowFinder, findsWidgets);

      // Line 4 ("Ano kisetsu ga ima me no mae") should be active
      final activeRow = tester.widget<LyricLineWidget>(rowFinder.at(4));
      expect(activeRow.isActive, isTrue);
      expect(activeRow.line.text, equals('Ano kisetsu ga ima me no mae'));
    },
  );

  testWidgets(
    'LyricsSheet transitions active line styling when playback position advances',
    (tester) async {
      final playerController =
          StreamController<PlayerStateSnapshot>.broadcast();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            trackLyricsProvider('track_1')
                .overrideWith((ref) => Stream.value(testLyrics)),
            playerStateProvider.overrideWith((ref) => playerController.stream),
          ],
          child: const CupertinoApp(home: LyricsSheet(track: testTrack)),
        ),
      );

      // Initial tick at 2 seconds (Line 0 active)
      playerController.add(
        const PlayerStateSnapshot(
          currentTrack: testTrack,
          position: Duration(milliseconds: 2000),
        ),
      );
      await tester.pumpAndSettle();

      var rows = find.byType(LyricLineWidget);
      expect(tester.widget<LyricLineWidget>(rows.at(0)).isActive, isTrue);
      expect(tester.widget<LyricLineWidget>(rows.at(1)).isActive, isFalse);

      // Advance playback to 7 seconds (Line 1 active)
      playerController.add(
        const PlayerStateSnapshot(
          currentTrack: testTrack,
          position: Duration(milliseconds: 7000),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();

      rows = find.byType(LyricLineWidget);
      expect(tester.widget<LyricLineWidget>(rows.at(0)).isActive, isFalse);
      expect(tester.widget<LyricLineWidget>(rows.at(1)).isActive, isTrue);

      await playerController.close();
    },
  );

  testWidgets(
    'LyricsSheet renders v1 word-synced lyrics cleanly without markup and highlights words',
    (tester) async {
      const rawWordSynced = '''
v1:<00:18.812>Look <00:19.063>in <00:19.228>my <00:19.413>eyes <00:20.185>
v1:<00:20.282>Searching <00:20.554>is <00:20.802>so <00:21.119>wrong <00:21.748>
''';

      final parsed = LrcParser.parse(rawWordSynced);
      final wordLyrics = TrackLyrics(
        id: 'lyric_ws',
        trackId: 'track_1',
        source: LyricSource.embeddedSynced,
        isSynchronized: true,
        lines: parsed.lines,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            trackLyricsProvider('track_1')
                .overrideWith((ref) => Stream.value(wordLyrics)),
            playerStateProvider.overrideWith(
              (ref) => Stream.value(
                const PlayerStateSnapshot(
                  currentTrack: testTrack,
                  position: Duration(
                    milliseconds: 19100,
                  ), // Inside word 1 ("in")
                ),
              ),
            ),
          ],
          child: const CupertinoApp(home: LyricsSheet(track: testTrack)),
        ),
      );

      await tester.pumpAndSettle();

      // Ensure raw markup is NOT rendered
      expect(find.textContaining('v1:'), findsNothing);
      expect(find.textContaining('<00:'), findsNothing);

      // Line widgets are rendered
      final lineWidgets = find.byType(LyricLineWidget);
      expect(lineWidgets, findsNWidgets(2));

      // Line 0 is active
      final activeLine = tester.widget<LyricLineWidget>(lineWidgets.at(0));
      expect(activeLine.isActive, isTrue);
      expect(activeLine.line.hasWords, isTrue);
      expect(activeLine.line.words.length, equals(4));

      // WordSyncedLyricText widget is used
      expect(find.byType(WordSyncedLyricText), findsWidgets);
    },
  );

  testWidgets(
    'LyricsSheet manual scrolling reveals Return to current line button and pauses auto-scrolling',
    (tester) async {
      final playerController =
          StreamController<PlayerStateSnapshot>.broadcast();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            trackLyricsProvider('track_1')
                .overrideWith((ref) => Stream.value(testLyrics)),
            playerStateProvider.overrideWith((ref) => playerController.stream),
          ],
          child: const CupertinoApp(home: LyricsSheet(track: testTrack)),
        ),
      );

      playerController.add(
        const PlayerStateSnapshot(
          currentTrack: testTrack,
          position: Duration(milliseconds: 1000),
        ),
      );
      await tester.pumpAndSettle();

      // Initially, "Current line" floating button should not be visible
      expect(find.text('Current line'), findsNothing);

      // Perform a drag gesture on the ListView to trigger user manual scroll
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -200));
      await tester.pumpAndSettle();
      final scroll = tester.widget<CustomScrollView>(
        find.byType(CustomScrollView),
      );
      final manualOffset = scroll.controller!.offset;

      // "Current line" floating button should now be visible
      expect(find.text('Current line'), findsOneWidget);

      // Advance playback to line 2 while user is scrolled away
      playerController.add(
        const PlayerStateSnapshot(
          currentTrack: testTrack,
          position: Duration(milliseconds: 11000),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();

      expect(scroll.controller!.offset, manualOffset);

      // Button is still visible since user has not returned
      expect(find.text('Current line'), findsOneWidget);

      // Tap "Current line" button to resume auto-following
      await tester.tap(find.text('Current line'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();

      // Button should now be dismissed / hidden
      expect(find.text('Current line'), findsNothing);
      final rows = tester.widgetList<LyricLineWidget>(
        find.byType(LyricLineWidget),
      );
      expect(rows.singleWhere((row) => row.isActive).line.timestampMs, 10000);

      await playerController.close();
    },
  );

  testWidgets('LyricsSheet tapping a lyric line seeks playback to timestamp', (
    tester,
  ) async {
    final fakePlayback = FakePlaybackRepository();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          trackLyricsProvider('track_1')
              .overrideWith((ref) => Stream.value(testLyrics)),
          playerStateProvider.overrideWith(
            (ref) => Stream.value(
              const PlayerStateSnapshot(
                currentTrack: testTrack,
                position: Duration(milliseconds: 0),
              ),
            ),
          ),
          playbackRepositoryProvider.overrideWithValue(fakePlayback),
        ],
        child: const CupertinoApp(home: LyricsSheet(track: testTrack)),
      ),
    );

    await tester.pumpAndSettle();

    // Tap line 2: 'Mayonaka no door o tataki' (timestamp: 10000ms)
    await tester.tap(find.text('Mayonaka no door o tataki'));
    await tester.pumpAndSettle();

    expect(
      fakePlayback.lastSeekPosition,
      equals(const Duration(milliseconds: 10000)),
    );
  });

  testWidgets('A lyric preview cannot seek another song', (tester) async {
    final playback = FakePlaybackRepository();
    final otherTrack = testTrack.copyWith(id: 'other');
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          trackLyricsProvider(testTrack.id)
              .overrideWith((ref) => Stream.value(testLyrics)),
          playerStateProvider.overrideWith(
            (ref) => Stream.value(
              PlayerStateSnapshot(
                currentTrack: otherTrack,
                position: const Duration(seconds: 11),
              ),
            ),
          ),
          playbackRepositoryProvider.overrideWithValue(playback),
        ],
        child: const CupertinoApp(home: LyricsSheet(track: testTrack)),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      tester.widgetList<LyricLineWidget>(find.byType(LyricLineWidget)),
      everyElement(
        isA<LyricLineWidget>().having((row) => row.isActive, 'active', false),
      ),
    );
    await tester.tap(find.text('First intro line'));
    expect(playback.lastSeekPosition, isNull);
  });

  testWidgets('LyricsSheet renders plain unsynchronized lyrics correctly', (
    tester,
  ) async {
    const plainLyrics = TrackLyrics(
      id: 'lyric_plain',
      trackId: 'track_1',
      source: LyricSource.embeddedPlain,
      isSynchronized: false,
      lines: [
        LyricLine(timestampMs: 0, text: 'First unsynced line', sequence: 0),
        LyricLine(timestampMs: 0, text: 'Second unsynced line', sequence: 1),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          trackLyricsProvider('track_1')
              .overrideWith((ref) => Stream.value(plainLyrics)),
          playerStateProvider.overrideWith(
            (ref) => Stream.value(const PlayerStateSnapshot()),
          ),
        ],
        child: const CupertinoApp(home: LyricsSheet(track: testTrack)),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('First unsynced line'), findsOneWidget);
    expect(find.text('Second unsynced line'), findsOneWidget);
    // Plain lyrics should not render LyricLineWidget widgets
    expect(find.byType(LyricLineWidget), findsNothing);
  });

  testWidgets(
    'LyricsSheet shows clean empty state when no lyrics are available',
    (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            onlineLyricsProvider.overrideWith((ref, request) async => null),
            trackLyricsProvider('track_1')
                .overrideWith((ref) => Stream.value(null)),
            playerStateProvider.overrideWith(
              (ref) => Stream.value(const PlayerStateSnapshot()),
            ),
          ],
          child: const CupertinoApp(home: LyricsSheet(track: testTrack)),
        ),
      );

      await tester.pumpAndSettle();

      expect(
        find.text("Lyrics aren't available for this song."),
        findsOneWidget,
      );
      expect(find.byIcon(CupertinoIcons.quote_bubble), findsOneWidget);
    },
  );

  testWidgets(
    'LyricsSheet pause does not trigger unnecessary scrolling and resume continues sync',
    (tester) async {
      final playerController =
          StreamController<PlayerStateSnapshot>.broadcast();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            trackLyricsProvider('track_1')
                .overrideWith((ref) => Stream.value(testLyrics)),
            playerStateProvider.overrideWith((ref) => playerController.stream),
          ],
          child: const CupertinoApp(home: LyricsSheet(track: testTrack)),
        ),
      );

      // Playback active at 5.5 seconds (line 1 active)
      playerController.add(
        const PlayerStateSnapshot(
          currentTrack: testTrack,
          isPlaying: true,
          position: Duration(milliseconds: 5500),
        ),
      );
      await tester.pumpAndSettle();

      var rows = find.byType(LyricLineWidget);
      expect(tester.widget<LyricLineWidget>(rows.at(1)).isActive, isTrue);

      // Playback paused at 5.5 seconds (line 1 remains active)
      playerController.add(
        const PlayerStateSnapshot(
          currentTrack: testTrack,
          isPlaying: false,
          position: Duration(milliseconds: 5500),
        ),
      );
      await tester.pumpAndSettle();

      rows = find.byType(LyricLineWidget);
      expect(tester.widget<LyricLineWidget>(rows.at(1)).isActive, isTrue);

      // Playback resumed and advances to 10.5 seconds (line 2 active)
      playerController.add(
        const PlayerStateSnapshot(
          currentTrack: testTrack,
          isPlaying: true,
          position: Duration(milliseconds: 10500),
        ),
      );
      await tester.pumpAndSettle();

      rows = find.byType(LyricLineWidget);
      expect(tester.widget<LyricLineWidget>(rows.at(1)).isActive, isFalse);
      expect(tester.widget<LyricLineWidget>(rows.at(2)).isActive, isTrue);

      await playerController.close();
    },
  );

  testWidgets(
    'WordSyncedLyricText renders simulated feathered line sweep on active line without word timestamps',
    (tester) async {
      const standardLine = LyricLine(
        timestampMs: 5000,
        text: 'Standard LRC line',
        sequence: 0,
      );

      await tester.pumpWidget(
        const CupertinoApp(
          home: Center(
            child: WordSyncedLyricText(
              line: standardLine,
              position: Duration(milliseconds: 6500),
              isActive: true,
              isDark: true,
              style: TextStyle(fontSize: 20),
              nextLineTimestampMs: 9000,
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Expect single text widget and ShaderMask for feathered line sweep
      expect(find.text('Standard LRC line'), findsOneWidget);
      expect(find.byType(ShaderMask), findsOneWidget);
    },
  );

  testWidgets(
    'WordSyncedLyricText renders feathered word highlight on active word',
    (tester) async {
      const wordLine = LyricLine(
        timestampMs: 5000,
        text: 'Hello world',
        sequence: 0,
        words: [
          LyricWord(index: 0, text: 'Hello', startMs: 5000, endMs: 6000),
          LyricWord(index: 1, text: 'world', startMs: 6000, endMs: 7000),
        ],
      );

      // Position halfway through first word
      await tester.pumpWidget(
        const CupertinoApp(
          home: Center(
            child: WordSyncedLyricText(
              line: wordLine,
              position: Duration(milliseconds: 5500),
              isActive: true,
              isDark: true,
              style: TextStyle(fontSize: 20),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('Hello'), findsOneWidget);
      expect(find.text('world'), findsOneWidget);
      // Active word has ShaderMask feathered glow
      expect(find.byType(ShaderMask), findsOneWidget);
    },
  );

  testWidgets(
    'LyricLineWidget wraps active line in RepaintBoundary for 60/120 FPS frame isolation',
    (tester) async {
      const line = LyricLine(
        timestampMs: 5000,
        text: 'Isolated line',
        sequence: 0,
      );

      await tester.pumpWidget(
        ProviderScope(
          child: CupertinoApp(
            home: LyricLineWidget(
              line: line,
              position: const Duration(milliseconds: 5000),
              isActive: true,
              isDark: true,
              onTap: () {},
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.byType(RepaintBoundary), findsWidgets);
    },
  );
}
