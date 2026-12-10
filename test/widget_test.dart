import 'package:drift/native.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:musii/app/app.dart';
import 'package:musii/app/bootstrap/providers.dart';
import 'package:musii/app/router/app_router.dart';
import 'package:musii/core/database/app_database.dart';
import 'package:musii/features/last_fm/presentation/providers/last_fm_providers.dart';
import 'package:musii/features/library/domain/entities/music_entities.dart';
import 'package:musii/features/playback/domain/entities/playback_repository.dart';
import 'package:musii/features/playback/domain/entities/playback_state.dart';
import 'package:musii/features/playback/presentation/pages/queue_page.dart';
import 'package:musii/features/youtube_music/presentation/youtube_music_song_sharing.dart';

class _Playback extends Mock implements PlaybackRepository {}

void main() {
  setUp(() {
    const catalog = MethodChannel('musii/youtube_music');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
      catalog,
      (_) async => {'sections': <Object>[]},
    );
    addTearDown(() => messenger.setMockMethodCallHandler(catalog, null));
  });

  testWidgets('MusiiApp opens a populated Playing Next sheet', (tester) async {
    const currentTrack = Track(
      id: 'current',
      driveFileId: 'drive-current',
      sourceId: 'drive-source',
      title: 'Current track',
      normalizedTitle: 'current track',
    );
    const upcomingTrack = Track(
      id: 'upcoming',
      driveFileId: 'drive-upcoming',
      sourceId: 'drive-source',
      title: 'Upcoming track',
      normalizedTitle: 'upcoming track',
    );
    const snapshot = PlayerStateSnapshot(
      currentTrack: currentTrack,
      queueItems: [
        QueueItem(id: 'current-entry', track: currentTrack),
        QueueItem(id: 'upcoming-entry', track: upcomingTrack),
      ],
    );

    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    appRouter.go('/now-playing');
    addTearDown(() => appRouter.go('/home'));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(database),
          lastScrobbledTrackProvider.overrideWith((ref) => Stream.value(null)),
          playerStateProvider.overrideWith((ref) => Stream.value(snapshot)),
          trackLyricsProvider.overrideWith(
            (ref, trackId) => Stream.value(null),
          ),
        ],
        child: const MusiiApp(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(CupertinoIcons.text_badge_plus).first);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Playing Next'), findsOneWidget);
    expect(find.text('1 song up next'), findsOneWidget);
    expect(find.text('Upcoming track'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(QueuePage),
        matching: find.byType(ReorderableDragStartListener),
      ),
      findsOneWidget,
    );

    // Let Drift finish cancelling the favorite-status query.
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 100));
  });

  testWidgets('cold and warm song links open a song preview inside Musii', (
    tester,
  ) async {
    const firstId = 'dQw4w9WgXcQ';
    const secondId = 'kJQP7kiw5Fk';
    const origin = 'https://jam.blackpiratex.com/song';
    String? pending = '$origin/$firstId';
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(songLinksPlatform, (call) async {
      expect(call.method, 'takeLink');
      final link = pending;
      pending = null;
      return link;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(songLinksPlatform, null),
    );
    messenger.setMockMethodCallHandler(
      const MethodChannel('musii/youtube_music'),
      (call) async {
        if (call.method == 'getTrack') {
          final id = (call.arguments as Map)['videoId'];
          return {
            'title': id == firstId
                ? 'First shared track'
                : 'Second shared track',
            'artist': 'Shared artist',
            'albumName': 'Shared release',
          };
        }
        return {'sections': <Object>[]};
      },
    );

    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final playback = _Playback();
    const second = Track(
      id: 'youtube_$secondId',
      sourceId: 'source_youtube_music',
      youtubeVideoId: secondId,
      title: 'Second shared track',
      normalizedTitle: 'second shared track',
      artistName: 'Shared artist',
      albumName: 'Shared release',
    );
    when(() => playback.playLast(second)).thenAnswer((_) async {});
    appRouter.go('/home');
    addTearDown(() => appRouter.go('/home'));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(database),
          playbackRepositoryProvider.overrideWithValue(playback),
          playerStateProvider.overrideWith(
            (_) => Stream.value(const PlayerStateSnapshot()),
          ),
        ],
        child: const MusiiApp(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('First shared track'), findsOneWidget);
    verifyZeroInteractions(playback);

    pending = '$origin/$secondId';
    await messenger.handlePlatformMessage(
      songLinksPlatform.name,
      const StandardMethodCodec().encodeMethodCall(
        const MethodCall('linkAvailable'),
      ),
      null,
    );
    await tester.pumpAndSettle();
    expect(find.text('Second shared track'), findsOneWidget);
    expect(find.text('First shared track'), findsNothing);

    await tester.tap(find.text('Add to Queue'));
    await tester.pumpAndSettle();
    verify(() => playback.playLast(second)).called(1);
    expect(find.text('Shared Song'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 100));
  });

  testWidgets('MusiiApp launches and renders primary tabs', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const ProviderScope(child: MusiiApp()));

    // Initial frame
    await tester.pump();

    // Verify Cupertino tab labels
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Library'), findsOneWidget);
    expect(find.text('Search'), findsOneWidget);
    expect(find.text('Settings'), findsOneWidget);

    // Switch to Library tab
    await tester.tap(find.text('Library'));
    await tester.pump();

    // Switch to Search tab
    await tester.tap(find.text('Search'));
    await tester.pump();

    // Switch to Settings tab
    await tester.tap(find.text('Settings'));
    await tester.pump();

    expect(find.text('Settings'), findsWidgets);

    // Unmount and flush pending cleanup timers from stream query cancellation
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 100));
  });
}
