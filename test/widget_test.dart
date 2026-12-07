import 'package:drift/native.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:musii/app/app.dart';
import 'package:musii/app/bootstrap/providers.dart';
import 'package:musii/app/router/app_router.dart';
import 'package:musii/core/database/app_database.dart';
import 'package:musii/features/last_fm/presentation/providers/last_fm_providers.dart';
import 'package:musii/features/library/domain/entities/music_entities.dart';
import 'package:musii/features/playback/domain/entities/playback_state.dart';
import 'package:musii/features/playback/presentation/pages/queue_page.dart';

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
