import 'dart:async';
import 'dart:io';
import 'dart:ui' show ImageByteFormat;

import 'package:flutter/cupertino.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:musii/app/bootstrap/providers.dart';
import 'package:musii/app/theme/app_theme.dart';
import 'package:musii/core/filesystem/app_file_system.dart';
import 'package:musii/features/cache/presentation/local_audio_availability.dart';
import 'package:musii/features/library/domain/entities/music_entities.dart';
import 'package:musii/features/lyrics/data/lyric_image_export.dart';
import 'package:musii/features/lyrics/domain/entities/lyric_model.dart';
import 'package:musii/features/lyrics/domain/services/lrc_parser.dart';
import 'package:musii/features/lyrics/presentation/pages/lyrics_sheet.dart';
import 'package:musii/features/lyrics/presentation/sharing/lyric_image_flow.dart';
import 'package:musii/features/playback/domain/entities/playback_repository.dart';
import 'package:musii/features/playback/domain/entities/playback_state.dart';
import 'package:musii/features/settings/data/repositories/settings_repository_impl.dart';

class _Playback extends Mock implements PlaybackRepository {}

class _Settings extends Mock implements SettingsRepository {}

const _track = Track(
  id: 'kite',
  sourceId: 'library',
  title: 'Paper Kites',
  normalizedTitle: 'paper kites',
  artistName: 'The Cloud Surveyors',
  durationMs: 31000,
);
const _second = Track(
  id: 'road',
  sourceId: 'library',
  title: 'A Winding Road',
  normalizedTitle: 'a winding road',
  durationMs: 22000,
);
const _timed =
    '[00:02]Above the rooftops\n[00:07]Paper kites drift\n'
    '[00:11]The last bell rings\n[00:15]Shadows cross the schoolyard\n'
    '[00:19]Footsteps head for home\n[00:23]The hills keep watch';

TrackLyrics _lyrics(
  Track track,
  String raw, {
  LyricSource source = LyricSource.sidecarLrc,
}) {
  final parsed = LrcParser.parse(raw);
  return TrackLyrics(
    id: 'stored-${track.id}',
    trackId: track.id,
    source: source,
    isSynchronized: parsed.isSynchronized,
    rawText: raw,
    lines: parsed.lines,
  );
}

final _shareLyrics = find.bySemanticsLabel('Share lyrics');
final _continue = find.widgetWithText(CupertinoButton, 'Continue');
final _closeSharing = find.bySemanticsLabel('Close lyrics sharing');
final _artifacts = Platform.environment['MUSII_LYRIC_IMAGE_SCREENSHOTS'];
final _font = Platform.environment['MUSII_LYRIC_IMAGE_FONT'];
final _screen = GlobalKey();

Future<void> _capture(WidgetTester tester, String name) async {
  final path = _artifacts;
  if (path == null) return;
  await tester.pumpAndSettle();
  await tester.runAsync(() async {
    final boundary =
        _screen.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 2);
    try {
      final png = (await image.toByteData(format: ImageByteFormat.png))!;
      await Directory(path).create(recursive: true);
      await File('$path/$name.png').writeAsBytes(png.buffer.asUint8List());
    } finally {
      image.dispose();
    }
  });
}

class _Fixture {
  _Fixture(this.tester);
  final WidgetTester tester;
  final player = StreamController<PlayerStateSnapshot>.broadcast();
  final changes = StreamController<TrackLyrics?>.broadcast();
  final playback = _Playback();
  final savedOptions = <String>[];
  PlayerStateSnapshot? _current;

  Future<void> mount({
    TrackLyrics? lyrics,
    TrackLyrics? onlineLyrics,
    Track track = _track,
    bool follow = true,
    int position = 7500,
    double scale = 1,
    Brightness brightness = Brightness.dark,
    Color accent = AppTheme.accentColor,
    LyricImageExporter? exporter,
  }) async {
    final settings = _Settings();
    when(() => settings.getLyricImageOptions()).thenAnswer((_) async => null);
    when(() => settings.setLyricImageOptions(any())).thenAnswer((call) async {
      savedOptions.add(call.positionalArguments.single as String);
    });
    when(() => playback.seek(any())).thenAnswer((_) async {});
    addTearDown(() async {
      await player.close();
      await changes.close();
    });
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = scale > 1
        ? const Size(345, 620)
        : const Size(395, 820);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          playerStateProvider.overrideWith(
            (ref) => Stream.multi((sink) {
              final current = _current;
              if (current != null) sink.addSync(current);
              final sub = player.stream.listen(sink.addSync);
              sink.onCancel = sub.cancel;
            }),
          ),
          playbackRepositoryProvider.overrideWithValue(playback),
          localAudioAvailabilityProvider.overrideWith((_) async => {}),
          settingsRepositoryProvider.overrideWithValue(settings),
          trackLyricsProvider.overrideWith(
            (ref, id) => id == _track.id
                ? Stream.multi((sink) {
                    sink.addSync(lyrics);
                    final subscription = changes.stream.listen(sink.addSync);
                    sink.onCancel = subscription.cancel;
                  })
                : Stream.value(_lyrics(_second, 'A road runs east.')),
          ),
          onlineLyricsProvider.overrideWith(
            (_, request) async =>
                request.track.id == track.id ? onlineLyrics : null,
          ),
          if (exporter != null)
            lyricImageExporterProvider.overrideWithValue(exporter),
        ],
        child: RepaintBoundary(
          key: _screen,
          child: CupertinoApp(
            debugShowCheckedModeBanner: false,
            theme: CupertinoThemeData(
              brightness: brightness,
              primaryColor: accent,
              primaryContrastingColor: CupertinoColors.white,
              textTheme: _font == null
                  ? null
                  : const CupertinoTextThemeData(
                      textStyle: TextStyle(fontFamily: 'Roboto', fontSize: 17),
                      actionTextStyle: TextStyle(
                        fontFamily: 'Roboto',
                        fontSize: 17,
                        color: Color(0xffeccaff),
                      ),
                      navTitleTextStyle: TextStyle(
                        fontFamily: 'Roboto',
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
            ),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: TextScaler.linear(scale)),
              child: child!,
            ),
            home: Builder(
              builder: (context) => CupertinoPageScaffold(
                navigationBar: const CupertinoNavigationBar(
                  middle: Text('Now Playing'),
                ),
                child: Center(
                  child: CupertinoButton(
                    onPressed: () =>
                        showLyricsSheet(context, track, followPlayback: follow),
                    child: const Text('Open Lyrics'),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    advance(follow ? track : _second, position: position, occurrence: 'first');
    await tester.pump();
    await tester.tap(find.text('Open Lyrics'));
    await settle();
  }

  void advance(Track track, {int position = 0, required String occurrence}) {
    final snapshot = PlayerStateSnapshot(
      currentTrack: track,
      position: Duration(milliseconds: position),
      duration: Duration(milliseconds: track.durationMs),
      queueItems: [QueueItem(id: occurrence, track: track)],
    );
    _current = snapshot;
    player.add(snapshot);
  }

  Future<void> settle() async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));
    await tester.pump();
  }

  Future<void> tap(Finder finder) async {
    await tester.tap(finder);
    await settle();
  }

  Future<void> preview() async {
    await tap(_continue);
    if (find.text('I Have Permission').evaluate().isNotEmpty) {
      await tap(find.text('I Have Permission'));
    }
  }

  Future<void> back() async {
    await tester.binding.handlePopRoute();
    await settle();
  }
}

void main() {
  setUpAll(() async {
    registerFallbackValue(Duration.zero);
    final font = _font;
    if (font == null) return;
    final bytes = ByteData.sublistView(await File(font).readAsBytes());
    await (FontLoader('Roboto')..addFont(Future.value(bytes))).load();
    try {
      await (FontLoader('packages/cupertino_icons/CupertinoIcons')..addFont(
            rootBundle.load(
              'packages/cupertino_icons/assets/CupertinoIcons.ttf',
            ),
          ))
          .load();
    } on FlutterError {
      // Some Flutter test runners already resolve the icon font.
    }
  });

  testWidgets(
    'selection never seeks and stays on the captured track and occurrence',
    (tester) async {
      final fixture = _Fixture(tester);
      await fixture.mount(lyrics: _lyrics(_track, _timed));
      expect(_shareLyrics, findsOneWidget);
      await fixture.tap(find.text('Paper kites drift'));
      verify(() => fixture.playback.seek(const Duration(seconds: 7))).called(1);
      await fixture.tap(_shareLyrics);
      expect(find.text('1 of 5 lines selected'), findsOneWidget);
      expect(
        find.byKey(const ValueKey(('image-share-line', 1))),
        findsOneWidget,
      );
      await fixture.tap(find.text('The last bell rings'));
      expect(find.text('2 of 5 lines selected'), findsOneWidget);
      verifyNever(() => fixture.playback.seek(const Duration(seconds: 11)));
      await fixture.tap(find.text('The hills keep watch'));
      expect(find.text('5 of 5 lines selected'), findsOneWidget);
      await _capture(tester, 'musii-lyrics-selection');

      fixture.advance(
        _track.copyWith(title: 'Updated title'),
        occurrence: 'second',
      );
      await fixture.settle();
      fixture.advance(_second, occurrence: 'third');
      await fixture.settle();
      expect(find.text('Paper Kites'), findsOneWidget);
      expect(find.text('A Winding Road'), findsNothing);

      await fixture.preview();
      expect(find.text('Share Lyrics'), findsOneWidget);
      final preview = find.byKey(const ValueKey('lyric-card-preview'));
      expect(tester.getSize(preview).aspectRatio, closeTo(9 / 16, 0.001));
      await _capture(tester, 'musii-lyrics-preview');
      final square = find.text('Square');
      await tester.ensureVisible(square);
      await fixture.tap(square);
      expect(tester.getSize(preview).aspectRatio, closeTo(1, 0.001));
      expect(fixture.savedOptions.single, contains('"format":"square"'));
      await fixture.back();
      expect(find.text('5 of 5 lines selected'), findsOneWidget);
      await fixture.preview();
      expect(tester.getSize(preview).aspectRatio, closeTo(1, 0.001));
      await fixture.tap(_closeSharing);
      expect(find.text('A Winding Road'), findsOneWidget);
      expect(find.text('A road runs east.'), findsOneWidget);
    },
  );

  testWidgets(
    'small large-type library preview starts empty and supports long press and Back',
    (tester) async {
      final fixture = _Fixture(tester);
      await fixture.mount(
        lyrics: _lyrics(
          _track,
          'The kite rises.\nA cloud crosses the wide valley.',
        ),
        follow: false,
        scale: 2,
        brightness: Brightness.light,
        accent: CupertinoColors.systemTeal,
      );
      await fixture.tap(_shareLyrics);
      expect(find.text('0 of 5 lines selected'), findsOneWidget);
      expect(tester.widget<CupertinoButton>(_continue).onPressed, isNull);
      await fixture.back();
      await tester.longPress(find.text('The kite rises.'));
      await fixture.settle();
      expect(find.text('1 of 5 lines selected'), findsOneWidget);
      final primaryButton = find.descendant(
        of: _continue,
        matching: find.byType(DecoratedBox),
      );
      final decoration = tester
          .widgetList<DecoratedBox>(primaryButton)
          .map((box) => box.decoration)
          .whereType<BoxDecoration>()
          .singleWhere((decoration) => decoration.gradient != null);
      final gradient = decoration.gradient! as LinearGradient;
      expect(
        gradient.colors.first,
        Color.lerp(
          CupertinoColors.systemTeal.color,
          CupertinoColors.white,
          0.14,
        ),
      );

      await fixture.preview();
      final thumbnail = find.byType(CupertinoSwitch);
      await tester.scrollUntilVisible(
        thumbnail,
        160,
        scrollable: find.descendant(
          of: find.byKey(const PageStorageKey('image-share-preview')),
          matching: find.byType(Scrollable),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.widget<CupertinoSwitch>(thumbnail).value, isTrue);
      await fixture.tap(thumbnail);
      expect(tester.widget<CupertinoSwitch>(thumbnail).value, isFalse);
      expect(fixture.savedOptions.single, contains('"thumbnail":false'));
      await fixture.tap(find.bySemanticsLabel('Back to Selection'));
      expect(find.text('Select Lyrics'), findsOneWidget);
      await fixture.tap(find.text('Clear'));
      expect(find.text('0 of 5 lines selected'), findsOneWidget);
      await fixture.tap(_closeSharing);
      expect(find.text('Lyrics'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'instrumental gaps stay unselected and changes revoke preview access',
    (tester) async {
      final fixture = _Fixture(tester);
      await fixture.mount(lyrics: _lyrics(_track, _timed), position: 6700);
      await fixture.tap(_shareLyrics);
      expect(find.text('0 of 5 lines selected'), findsOneWidget);
      await fixture.tap(find.text('Above the rooftops'));
      await fixture.preview();
      expect(find.byKey(const ValueKey('lyric-card-preview')), findsOneWidget);
      fixture.changes.add(
        _lyrics(_track, 'Online lyric fixture.', source: LyricSource.lrclib),
      );
      await fixture.settle();
      expect(find.textContaining('These lyrics have changed'), findsOneWidget);
      expect(
        tester
            .widget<CupertinoButton>(
              find.widgetWithText(CupertinoButton, 'Share'),
            )
            .onPressed,
        isNull,
      );
      await fixture.tap(_closeSharing);
      await fixture.tap(_shareLyrics);
      expect(find.text('0 of 5 lines selected'), findsOneWidget);
      expect(find.text('Online lyric fixture.'), findsOneWidget);
    },
  );

  for (final source in [
    LyricSource.youtubeMusic,
    LyricSource.lrclib,
    LyricSource.netease,
    LyricSource.qqMusic,
  ]) {
    testWidgets('${source.name} lyrics open selection via both entry points', (
      tester,
    ) async {
      final fixture = _Fixture(tester);
      final track = source == LyricSource.youtubeMusic
          ? _track.copyWith(youtubeVideoId: 'fixture-only')
          : _track;
      await fixture.mount(
        track: track,
        onlineLyrics: _lyrics(track, _timed, source: source),
      );
      await fixture.tap(_shareLyrics);
      expect(find.text('1 of 5 lines selected'), findsOneWidget);
      await fixture.back();

      await tester.longPress(find.text('The last bell rings'));
      await fixture.settle();
      expect(find.text('1 of 5 lines selected'), findsOneWidget);
      final row = find.byKey(const ValueKey(('image-share-line', 2)));
      expect(
        tester
            .widgetList<Semantics>(
              find.ancestor(of: row, matching: find.byType(Semantics)),
            )
            .any((semantics) => semantics.properties.selected == true),
        isTrue,
      );
      verifyNever(() => fixture.playback.seek(any()));

      await fixture.preview();
      expect(find.text('Confirm Sharing Rights'), findsNothing);
      expect(find.byKey(const ValueKey('lyric-card-preview')), findsOneWidget);
      expect(
        tester
            .widget<CupertinoButton>(
              find.widgetWithText(CupertinoButton, 'Share'),
            )
            .onPressed,
        isNotNull,
      );
      if (source == LyricSource.lrclib) {
        fixture.advance(_second, occurrence: 'next');
        await fixture.settle();
        expect(
          find.byKey(const ValueKey('lyric-card-preview')),
          findsOneWidget,
        );
        fixture.changes.add(_lyrics(track, 'The lyrics were updated.'));
        await fixture.settle();
        expect(
          find.textContaining('These lyrics have changed'),
          findsOneWidget,
        );
        expect(find.byKey(const ValueKey('lyric-card-preview')), findsNothing);
      }
    });
  }

  testWidgets(
    'online lyrics show both entry-point messages when a credit is missing',
    (tester) async {
      final fixture = _Fixture(tester);
      final track = _track.copyWith(artistName: '');
      await fixture.mount(
        track: track,
        onlineLyrics: _lyrics(track, _timed, source: LyricSource.lrclib),
      );
      await fixture.tap(_shareLyrics);
      expect(
        find.textContaining('require the song title and artist name'),
        findsOneWidget,
      );
      await fixture.tap(find.text('OK'));
      await tester.longPress(find.text('Paper kites drift'));
      await fixture.settle();
      expect(find.textContaining('credits are missing'), findsOneWidget);
      expect(find.text('Select Lyrics'), findsNothing);
      expect(find.text('Use Library Lyrics'), findsNothing);
      verifyNever(() => fixture.playback.seek(any()));
    },
  );

  testWidgets(
    'from an incomplete online credit, eligible library lyrics open a new selection',
    (tester) async {
      final fixture = _Fixture(tester);
      final track = _track.copyWith(artistName: '');
      await fixture.mount(
        track: track,
        lyrics: _lyrics(track, 'The wind moves.'),
        onlineLyrics: _lyrics(track, _timed, source: LyricSource.lrclib),
      );
      // Model a provider that was already selected as its metadata changed.
      final context = tester.element(find.byType(LyricsSheet));
      ProviderScope.containerOf(context)
          .read(lyricsSourceSelectionProvider.notifier)
          .select(LyricSource.lrclib);
      await fixture.settle();
      await fixture.tap(_shareLyrics);
      await fixture.tap(find.text('Use Library Lyrics'));
      expect(find.text('0 of 5 lines selected'), findsOneWidget);
      expect(find.text('The wind moves.'), findsOneWidget);
      expect(find.text('Paper kites drift'), findsNothing);
    },
  );

  testWidgets(
    'save denial, successful retry and chooser cancellation keep the draft',
    (tester) async {
      final fixture = _Fixture(tester);
      final directory = await tester.runAsync(
        () => Directory.systemTemp.createTemp('musii_widget_images_'),
      );
      addTearDown(() => directory!.delete(recursive: true));
      var saves = 0;
      final exporter = LyricImageExporter(
        fileSystem: AppFileSystem.instance,
        cacheRoot: () async => directory!,
        deliver: (destination, _) async {
          if (destination == LyricImageDestination.share) return false;
          if (saves++ == 0) throw PlatformException(code: 'PERMISSION');
          return true;
        },
      );
      await fixture.mount(lyrics: _lyrics(_track, _timed), exporter: exporter);
      await fixture.tap(_shareLyrics);
      await fixture.preview();
      Future<void> export(String label) async {
        await tester.runAsync(() async {
          await tester.tap(find.text(label));
          final button = find.widgetWithText(CupertinoButton, 'Save');
          for (var frame = 0; frame < 50; frame++) {
            await tester.pump();
            if (tester.widget<CupertinoButton>(button).onPressed != null &&
                frame > 0) {
              break;
            }
            await Future<void>.delayed(const Duration(milliseconds: 10));
          }
        });
        await fixture.settle();
      }

      await export('Save');
      expect(find.textContaining('Allow storage access'), findsOneWidget);
      await export('Save');
      expect(find.text('Saved to Pictures/Musii.'), findsOneWidget);
      await export('Share');
      expect(find.text('Share Lyrics'), findsOneWidget);
      expect(find.byKey(const ValueKey('lyric-card-preview')), findsOneWidget);
      expect(find.textContaining('Couldn’t export'), findsNothing);
      await fixture.back();
      expect(find.text('1 of 5 lines selected'), findsOneWidget);
    },
  );
}
