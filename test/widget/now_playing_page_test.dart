import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart' show Slider;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:musii/app/bootstrap/providers.dart';
import 'package:musii/features/last_fm/presentation/providers/last_fm_providers.dart';
import 'package:musii/features/library/presentation/widgets/track_overflow_sheet.dart';
import 'package:musii/features/library/domain/entities/music_entities.dart';
import 'package:musii/features/library/presentation/widgets/audio_info_sheet.dart';
import 'package:musii/features/playback/data/repositories/playback_repository_impl.dart';
import 'package:musii/features/playback/domain/entities/playback_repository.dart';
import 'package:musii/features/playback/domain/entities/playback_state.dart';
import 'package:musii/features/playback/domain/entities/sleep_timer.dart';
import 'package:musii/features/playback/presentation/pages/now_playing_page.dart';

class MockPlaybackRepository extends Mock implements PlaybackRepository {}

class _MockAudioHandler extends Mock implements MusiiAudioHandler {}

void main() {
  const testTrack = Track(
    id: 'track_test_1',
    driveFileId: 'drive_1',
    sourceId: 'source_1',
    title: 'Mayonaka no Door / Stay With Me',
    normalizedTitle: 'mayonaka no door stay with me',
    artistName: 'Miki Matsubara',
    albumName: 'Miki Matsubara Best Collection',
    format: 'FLAC',
    bitrate: 706000,
    durationMs: 243000,
    fileSize: 21500000,
  );

  testWidgets('Now Playing animates, updates, and cancels the sleep timer', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final timer = SoloSleepTimerController();
    addTearDown(timer.dispose);
    final audio = _MockAudioHandler();
    when(
      () => audio.setSleepTimer(
        minutes: any(named: 'minutes'),
        finishCurrentSong: any(named: 'finishCurrentSong'),
      ),
    ).thenAnswer((invocation) {
      final minutes = invocation.namedArguments[#minutes] as int;
      timer.start(
        SoloSleepTimer.timed(
          minutes: minutes,
          endsAt: DateTime.now().add(Duration(minutes: minutes)),
          finishCurrentSong:
              invocation.namedArguments[#finishCurrentSong] as bool,
        ),
        () {},
      );
      return true;
    });
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          musiiAudioHandlerProvider.overrideWithValue(audio),
          soloSleepTimerProvider.overrideWithValue(timer),
          playerStateProvider.overrideWith(
            (ref) => Stream.value(
              const PlayerStateSnapshot(
                currentTrack: testTrack,
                duration: Duration(minutes: 4),
                position: Duration(minutes: 1),
                isPlaying: true,
              ),
            ),
          ),
          isTrackFavoriteProvider(testTrack.id)
              .overrideWith((ref) => Stream.value(false)),
          trackLyricsProvider(testTrack.id)
              .overrideWith((ref) => Stream.value(null)),
        ],
        child: const CupertinoApp(home: NowPlayingPage()),
      ),
    );
    await tester.pumpAndSettle();
    final moon = find.byKey(const Key('sleep-timer-button'));
    await tester.ensureVisible(moon);
    await tester.tap(moon);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    final title = find.text('Sleep Timer');
    final partialY = tester.getTopLeft(title).dy;
    await tester.pumpAndSettle();
    final settledY = tester.getTopLeft(title).dy;
    expect(partialY, greaterThan(settledY));
    expect(settledY, greaterThan(390));
    final finishSwitch = find.byType(CupertinoSwitch);
    expect(tester.widget<CupertinoSwitch>(finishSwitch).value, isTrue);
    expect(find.text('Time remaining'), findsNothing);
    expect(
      tester.getTopLeft(find.text('5 min')).dy,
      tester.getTopLeft(find.text('60 min')).dy,
    );
    await tester.tap(find.text('15 min'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Start Timer'));
    await tester.pumpAndSettle();
    verify(() => audio.setSleepTimer(minutes: 15)).called(1);
    expect(timer.value?.minutes, 15);

    await tester.ensureVisible(moon);
    await tester.tap(moon);
    await tester.pumpAndSettle();
    expect(find.text('Time remaining'), findsOneWidget);
    expect(find.text('15:00'), findsOneWidget);

    timer.finishSong('current');
    await tester.pumpAndSettle();
    expect(
      find.text('Finishing song · 3:00', findRichText: true),
      findsOneWidget,
    );
    expect(find.text('Finishing song'), findsOneWidget);
    expect(find.text('3:00'), findsOneWidget);
    await tester.tap(find.text('45 min'));
    await tester.tap(finishSwitch);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Update Timer'));
    await tester.pumpAndSettle();
    verify(() => audio.setSleepTimer(minutes: 45, finishCurrentSong: false))
        .called(1);
    expect(timer.value?.finishCurrentSong, isFalse);

    await tester.ensureVisible(moon);
    await tester.tap(moon);
    await tester.pumpAndSettle();
    expect(tester.widget<CupertinoSwitch>(finishSwitch).value, isFalse);
    await tester.fling(title, const Offset(0, 240), 2400);
    await tester.pumpAndSettle();
    expect(title, findsNothing);

    await tester.tap(moon);
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Close sleep timer'));
    await tester.pumpAndSettle();
    expect(title, findsNothing);
    expect(timer.value?.minutes, 45);

    await tester.tap(moon);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel Sleep Timer'));
    await tester.pumpAndSettle();
    expect(timer.value, isNull);
    expect(
      find.text('Finishing song · 3:00', findRichText: true),
      findsNothing,
    );
  });

  testWidgets('NowPlayingPage renders complete visual authority components', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          playerStateProvider.overrideWith(
            (ref) => Stream.value(
              const PlayerStateSnapshot(
                currentTrack: testTrack,
                duration: Duration(milliseconds: 243000),
                position: Duration(milliseconds: 103000),
                isPlaying: true,
              ),
            ),
          ),
          isTrackFavoriteProvider('track_test_1')
              .overrideWith((ref) => Stream.value(false)),
          trackLyricsProvider('track_test_1')
              .overrideWith((ref) => Stream.value(null)),
        ],
        child: const CupertinoApp(home: NowPlayingPage()),
      ),
    );

    await tester.pumpAndSettle();

    // Top Bar matching reference screenshot
    expect(find.text('Now Playing'), findsOneWidget);
    expect(find.byIcon(CupertinoIcons.chevron_down), findsOneWidget);

    // Track Metadata
    expect(find.text('Mayonaka no Door / Stay With Me'), findsOneWidget);
    expect(find.text('Miki Matsubara'), findsOneWidget);
    expect(find.text('Miki Matsubara Best Collection'), findsOneWidget);

    // Technical Badge (FLAC · 706 kbps)
    expect(find.text('FLAC · 706 kbps'), findsOneWidget);

    // Visible More Button (...)
    expect(find.byIcon(CupertinoIcons.ellipsis), findsOneWidget);

    // Scrubber & Times (1:43 and -2:20)
    expect(find.byType(Slider), findsOneWidget);
    expect(find.text('1:43'), findsOneWidget);
    expect(find.text('-2:20'), findsOneWidget);

    // Primary Controls
    expect(find.byIcon(CupertinoIcons.shuffle), findsOneWidget);
    expect(find.byIcon(CupertinoIcons.backward_end_fill), findsOneWidget);
    expect(find.byIcon(CupertinoIcons.pause_fill), findsOneWidget);
    expect(find.byIcon(CupertinoIcons.forward_end_fill), findsOneWidget);
    expect(find.byIcon(CupertinoIcons.repeat), findsOneWidget);

    // Bottom Secondary Controls (Favorite, Lyrics, Queue)
    expect(find.byIcon(CupertinoIcons.heart), findsOneWidget);
    expect(find.byIcon(CupertinoIcons.quote_bubble), findsOneWidget);
    expect(find.byIcon(CupertinoIcons.text_badge_plus), findsWidgets);
  });

  testWidgets('Tapping More button opens action sheet with all actions', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          lastFmAccountProvider.overrideWith((ref) => Stream.value(null)),
          playerStateProvider.overrideWith(
            (ref) => Stream.value(
              const PlayerStateSnapshot(
                currentTrack: testTrack,
                duration: Duration(milliseconds: 243000),
                position: Duration(milliseconds: 103000),
                isPlaying: true,
              ),
            ),
          ),
          isTrackFavoriteProvider('track_test_1')
              .overrideWith((ref) => Stream.value(false)),
          trackLyricsProvider('track_test_1')
              .overrideWith((ref) => Stream.value(null)),
        ],
        child: const CupertinoApp(home: NowPlayingPage()),
      ),
    );

    await tester.pumpAndSettle();

    // Tap More button
    await tester.tap(find.byIcon(CupertinoIcons.ellipsis));
    await tester.pumpAndSettle();

    // Verify Action Sheet items
    final overflow = find.byType(TrackOverflowSheet);
    expect(
      ModalRoute.of(tester.element(overflow)),
      isA<CupertinoSheetRoute<void>>(),
    );
    expect(find.text('Play Next'), findsOneWidget);
    expect(find.text('Add to Queue'), findsOneWidget);
    expect(find.text('Add to Playlist'), findsOneWidget);
    expect(find.text('Favorite'), findsOneWidget);
    expect(find.text('Download for Offline'), findsOneWidget);
    expect(find.text('Lyrics'), findsOneWidget);
    expect(find.text('Audio Information'), findsOneWidget);

    await tester.tapAt(const Offset(100, 16));
    await tester.pumpAndSettle();
    expect(overflow, findsNothing);
  });

  testWidgets('YouTube audio information updates from the selected stream', (
    tester,
  ) async {
    const track = Track(
      id: 'youtube_dQw4w9WgXcQ',
      sourceId: 'source_youtube_music',
      youtubeVideoId: 'dQw4w9WgXcQ',
      title: 'YouTube song',
      normalizedTitle: 'youtube song',
      artistName: 'Artist',
    );
    final player = StreamController<PlayerStateSnapshot>();
    addTearDown(player.close);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          playerStateProvider.overrideWith((ref) => player.stream),
          isTrackFavoriteProvider(track.id)
              .overrideWith((ref) => Stream.value(false)),
          trackLyricsProvider(track.id)
              .overrideWith((ref) => Stream.value(null)),
        ],
        child: const CupertinoApp(home: NowPlayingPage()),
      ),
    );
    player.add(const PlayerStateSnapshot(currentTrack: track));
    await tester.pumpAndSettle();
    await tester.tap(find.text('AUDIO'));
    await tester.pumpAndSettle();
    final sheet = find.byType(AudioInfoSheet);
    Finder info(String value) =>
        find.descendant(of: sheet, matching: find.text(value));
    expect(info('YouTube Music'), findsOneWidget);
    expect(info('Google Drive'), findsNothing);
    expect(info('YouTube album'), findsNothing);
    expect(info('Bitrate'), findsNothing);

    player.add(
      PlayerStateSnapshot(
        currentTrack: track.copyWith(
          albumName: 'YouTube album',
          format: 'm4a',
          bitrate: 137064,
          sampleRate: 44100,
          channels: 2,
          fileSize: 5983881,
        ),
      ),
    );
    await tester.pumpAndSettle();
    for (final value in [
      'YouTube album',
      'M4A',
      '137 kbps',
      '44.1 kHz',
      'Stereo',
      'Stream Size',
    ]) {
      expect(info(value), findsOneWidget);
    }
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(find.text('M4A · 137 kbps'), findsOneWidget);
    expect(find.text('YouTube album'), findsOneWidget);
  });

  testWidgets('Tapping chevron down button pops NowPlayingPage', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          playerStateProvider.overrideWith(
            (ref) => Stream.value(
              const PlayerStateSnapshot(
                currentTrack: testTrack,
                duration: Duration(milliseconds: 243000),
                position: Duration(milliseconds: 103000),
                isPlaying: true,
              ),
            ),
          ),
          isTrackFavoriteProvider('track_test_1')
              .overrideWith((ref) => Stream.value(false)),
          trackLyricsProvider('track_test_1')
              .overrideWith((ref) => Stream.value(null)),
        ],
        child: CupertinoApp(
          home: Builder(
            builder: (context) => CupertinoButton(
              child: const Text('Open'),
              onPressed: () => Navigator.of(context).push(
                CupertinoPageRoute(builder: (_) => const NowPlayingPage()),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    expect(find.byType(NowPlayingPage), findsOneWidget);

    // Tap chevron_down
    await tester.tap(find.byIcon(CupertinoIcons.chevron_down));
    await tester.pumpAndSettle();

    expect(find.byType(NowPlayingPage), findsNothing);
  });

  testWidgets('Swiping down from anywhere minimizes/pops NowPlayingPage', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          playerStateProvider.overrideWith(
            (ref) => Stream.value(
              const PlayerStateSnapshot(
                currentTrack: testTrack,
                duration: Duration(milliseconds: 243000),
                position: Duration(milliseconds: 103000),
                isPlaying: true,
              ),
            ),
          ),
          isTrackFavoriteProvider('track_test_1')
              .overrideWith((ref) => Stream.value(false)),
          trackLyricsProvider('track_test_1')
              .overrideWith((ref) => Stream.value(null)),
        ],
        child: CupertinoApp(
          home: Builder(
            builder: (context) => CupertinoButton(
              child: const Text('Open'),
              onPressed: () => Navigator.of(context).push(
                CupertinoPageRoute(builder: (_) => const NowPlayingPage()),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    expect(find.byType(NowPlayingPage), findsOneWidget);

    // Drag down anywhere (e.g. from the track title area)
    await tester.drag(
      find.text('Mayonaka no Door / Stay With Me'),
      const Offset(0, 300),
    );
    await tester.pumpAndSettle();

    expect(find.byType(NowPlayingPage), findsNothing);
  });

  testWidgets('Swiping up from anywhere opens Queue sheet', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          playerStateProvider.overrideWith(
            (ref) => Stream.value(
              const PlayerStateSnapshot(
                currentTrack: testTrack,
                duration: Duration(milliseconds: 243000),
                position: Duration(milliseconds: 103000),
                isPlaying: true,
              ),
            ),
          ),
          isTrackFavoriteProvider('track_test_1')
              .overrideWith((ref) => Stream.value(false)),
          trackLyricsProvider('track_test_1')
              .overrideWith((ref) => Stream.value(null)),
        ],
        child: const CupertinoApp(home: NowPlayingPage()),
      ),
    );

    await tester.pumpAndSettle();

    // Drag up from anywhere
    await tester.fling(
      find.text('Mayonaka no Door / Stay With Me'),
      const Offset(0, -600),
      1000,
    );
    await tester.pumpAndSettle();

    final queueTitle = find.text('Playing Next');
    expect(
      ModalRoute.of(tester.element(queueTitle)),
      isA<CupertinoSheetRoute<void>>(),
    );
  });

  testWidgets(
    'Tapping pause button on NowPlayingPage invokes repository.pause',
    (tester) async {
      final mockRepo = MockPlaybackRepository();
      when(() => mockRepo.pause()).thenAnswer((_) async {});

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            playbackRepositoryProvider.overrideWithValue(mockRepo),
            playerStateProvider.overrideWith(
              (ref) => Stream.value(
                const PlayerStateSnapshot(
                  currentTrack: testTrack,
                  duration: Duration(milliseconds: 243000),
                  position: Duration(milliseconds: 103000),
                  isPlaying: true,
                ),
              ),
            ),
            isTrackFavoriteProvider('track_test_1')
                .overrideWith((ref) => Stream.value(false)),
            trackLyricsProvider('track_test_1')
                .overrideWith((ref) => Stream.value(null)),
          ],
          child: const CupertinoApp(home: NowPlayingPage()),
        ),
      );

      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(CupertinoIcons.pause_fill));
      await tester.pump();
      verify(() => mockRepo.pause()).called(1);
    },
  );

  testWidgets(
    'Tapping play button on NowPlayingPage invokes repository.resume',
    (tester) async {
      final mockRepo = MockPlaybackRepository();
      when(() => mockRepo.resume()).thenAnswer((_) async {});

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            playbackRepositoryProvider.overrideWithValue(mockRepo),
            playerStateProvider.overrideWith(
              (ref) => Stream.value(
                const PlayerStateSnapshot(
                  currentTrack: testTrack,
                  duration: Duration(milliseconds: 243000),
                  position: Duration(milliseconds: 103000),
                  isPlaying: false,
                ),
              ),
            ),
            isTrackFavoriteProvider('track_test_1')
                .overrideWith((ref) => Stream.value(false)),
            trackLyricsProvider('track_test_1')
                .overrideWith((ref) => Stream.value(null)),
          ],
          child: const CupertinoApp(home: NowPlayingPage()),
        ),
      );

      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(CupertinoIcons.play_fill));
      await tester.pump();
      verify(() => mockRepo.resume()).called(1);
    },
  );
}
