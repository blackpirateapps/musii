import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart' show FontLoader;
import 'package:flutter_test/flutter_test.dart';
import 'package:musii/features/library/domain/entities/music_entities.dart';
import 'package:musii/features/lyrics/domain/entities/lyric_image_options.dart';
import 'package:musii/features/lyrics/domain/entities/lyric_model.dart';
import 'package:musii/features/lyrics/domain/services/lrc_parser.dart';
import 'package:musii/features/lyrics/domain/services/lyric_image_selection.dart';
import 'package:musii/features/lyrics/presentation/sharing/lyric_card.dart';
import 'package:musii/features/lyrics/presentation/widgets/lyrics_artwork_backdrop.dart';

const _track = Track(
  id: 'kite',
  sourceId: 'library',
  title: 'Paper Kites and the Far Side of the Valley',
  normalizedTitle: 'paper kites',
  artistName: 'The Cloud Surveyors of the North and the Seaside',
  durationMs: 20000,
);

LyricImageExcerpt excerpt(
  String content, {
  LyricSource source = LyricSource.sidecarLrc,
  Track track = _track,
}) {
  final parsed = LrcParser.parse(content);
  final lyrics = TrackLyrics(
    id: 'lyrics',
    trackId: track.id,
    source: source,
    isSynchronized: parsed.isSynchronized,
    rawText: content,
    lines: parsed.lines,
  );
  final rows = lyricImageRows(lyrics);
  const policy = LyricImagePolicy();
  final selection = LyricImageSelection(
    LyricImageSnapshot(track: track, lyrics: lyrics, rows: rows),
  );
  selection.toggle(0, policy);
  if (rows.length > 1) selection.toggle(rows.length - 1, policy);
  return selection.excerpt(policy, confirmed: true)!;
}

Future<void> main() async {
  TestWidgetsFlutterBinding.ensureInitialized();
  final artifactPath = Platform.environment['MUSII_LYRIC_IMAGE_SCREENSHOTS'];
  final artifactFont = Platform.environment['MUSII_LYRIC_IMAGE_FONT'];
  if (artifactFont != null) {
    await (FontLoader(
          'Roboto',
        )..addFont(File(artifactFont).readAsBytes().then(ByteData.sublistView)))
        .load();
  }

  testWidgets('online credits wrap and an oversized credit blocks rendering', (
    tester,
  ) async {
    final track = _track.copyWith(
      title: 'Paper Kites and the Far Side of the Valley Studio Sessions',
      artistName: 'The Cloud Surveyors and the Evening Choir of the North',
    );
    const square = LyricImageOptions(format: LyricImageFormat.square);
    final card = LyricCard.layout(
      LyricCardSpec(
        excerpt('Kites rise.', source: LyricSource.youtubeMusic, track: track),
        square,
        LyricCardAssets.fallback,
        const Locale('en'),
      ),
    )!;
    expect(card.footerBounds.height, greaterThan(124));
    expect(card.lyricBounds.bottom, lessThan(card.footerBounds.top));
    card.dispose();
    expect(
      () => LyricCard.layout(
        LyricCardSpec(
          excerpt(
            'Kites rise.',
            source: LyricSource.qqMusic,
            track: track.copyWith(
              artistName: List.filled(300, 'A long artist credit').join(' '),
            ),
          ),
          square,
          LyricCardAssets.fallback,
          const Locale('en'),
        ),
      ),
      throwsA(isA<LyricCardCreditsDoNotFit>()),
    );
  });

  testWidgets('every format and style fits mixed scripts above the footer', (
    tester,
  ) async {
    final short = excerpt('Kites rise.');
    final two = excerpt('Paper kites.\nA wide, bright sky.');
    final five = excerpt(
      'Paper kites.\n\nضوءٌ فوق التلال — dusk\n白い紙\nछोटी सी हवा\nA kite in flight 🪁',
    );
    expect(five.lineCount, 5);
    for (final format in LyricImageFormat.values) {
      for (final style in LyricImageStyle.values) {
        for (final lines in [short, two, five]) {
          final card = LyricCard.layout(
            LyricCardSpec(
              lines,
              LyricImageOptions(format: format, style: style),
              LyricCardAssets.fallback,
              const Locale('en'),
            ),
          )!;
          expect(card.size, Size(1080, format.height.toDouble()));
          expect(card.lyricBounds.left, 78);
          expect(card.lyricBounds.bottom, lessThan(card.footerBounds.top));
          expect(card.fontSize, greaterThanOrEqualTo(36));
          expect(card.footerBounds.right, 1002);
          if (format == LyricImageFormat.story) {
            expect(card.lyricBounds.top, greaterThanOrEqualTo(250));
            expect(card.size.height - card.footerBounds.bottom, 250);
          }
          card.dispose();
        }
      }
    }
    expect(
      LyricCard.layout(
        LyricCardSpec(
          excerpt(List.filled(440, 'kite').join()),
          const LyricImageOptions(format: LyricImageFormat.square),
          LyricCardAssets.fallback,
          const Locale('en'),
        ),
      ),
      isNull,
    );
    final wrapping = LyricCard.layout(
      LyricCardSpec(
        excerpt(List.filled(34, 'kite').join()),
        const LyricImageOptions(),
        LyricCardAssets.fallback,
        const Locale('en'),
      ),
    )!;
    expect(wrapping.lyricBounds.height, greaterThan(wrapping.fontSize * 2));
    wrapping.dispose();
  });

  testWidgets(
    'raster PNG matches painted preview pixels, including safe areas and footer',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1080, 1920);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final lines = excerpt(
        '[00:02]Above the rooftops\n[00:05]Paper kites drift.\n\n'
        '[00:08]The schoolyard stills.\n[00:11]A ribbon disappears.\n[00:16]The hills keep watch.',
      );
      final boundary = GlobalKey();
      final card = LyricCard.layout(
        LyricCardSpec(
          lines,
          const LyricImageOptions(),
          LyricCardAssets.fallback,
          const Locale('en'),
        ),
      )!;
      addTearDown(card.dispose);
      await tester.pumpWidget(
        RepaintBoundary(
          key: boundary,
          child: CustomPaint(painter: LyricCardPainter(card), size: card.size),
        ),
      );
      await tester.runAsync(() async {
        final boundaryRender =
            boundary.currentContext!.findRenderObject()!
                as RenderRepaintBoundary;
        final preview = await boundaryRender.toImage();
        final png = (await card.encodePng())!;
        final codec = await ui.instantiateImageCodec(png);
        final decoded = (await codec.getNextFrame()).image;
        try {
          expect(decoded.width, 1080);
          expect(decoded.height, 1920);
          final previewBytes = (await preview.toByteData())!.buffer
              .asUint8List();
          final pngBytes = (await decoded.toByteData())!.buffer.asUint8List();
          expect(previewBytes, orderedEquals(pngBytes));
          expect(pngBytes[3], 255);
          expect(pngBytes.last, 255);
          if (artifactPath != null) {
            await Directory(artifactPath).create(recursive: true);
            await File('$artifactPath/musii-lyrics-story.png')
                .writeAsBytes(png);
          }
        } finally {
          preview.dispose();
          decoded.dispose();
          codec.dispose();
        }
      });
    },
  );

  testWidgets(
    'both palettes retain readable text and saved PNGs use exact dimensions',
    (tester) async {
      await tester.runAsync(() async {
        final lines = excerpt('The wind moves.');
        final recorder = ui.PictureRecorder();
        final canvas = Canvas(recorder);
        canvas.drawColor(const Color(0xffffffed), BlendMode.src);
        canvas.drawRect(
          const Rect.fromLTWH(0, 30, 64, 34),
          Paint()..color = const Color(0xfff5a348),
        );
        final source = recorder.endRecording();
        final artwork = ImageInfo(image: await source.toImage(64, 64));
        source.dispose();
        final palette = (await LyricsArtworkPalette.fromImage(artwork.image))!;
        final assets = LyricCardAssets(artwork, palette);
        try {
          for (final options in [
            const LyricImageOptions(
              format: LyricImageFormat.square,
              style: LyricImageStyle.minimal,
              light: true,
              thumbnail: false,
            ),
            const LyricImageOptions(
              format: LyricImageFormat.portrait,
              style: LyricImageStyle.artwork,
            ),
          ]) {
            final card = LyricCard.layout(
              LyricCardSpec(lines, options, assets, const Locale('en')),
            )!;
            final png = (await card.encodePng())!;
            final codec = await ui.instantiateImageCodec(png);
            final image = (await codec.getNextFrame()).image;
            try {
              expect(image.width, 1080);
              expect(image.height, options.format.height);
              final pixels = (await image.toByteData())!.buffer.asUint8List();
              Color at(int x, int y) {
                final i = (y * 1080 + x) * 4;
                return Color.fromARGB(
                  pixels[i + 3],
                  pixels[i],
                  pixels[i + 1],
                  pixels[i + 2],
                );
              }

              final light = options.light;
              final page = at(1070, card.lyricBounds.center.dy.round());
              final contrast = light
                  ? (page.computeLuminance() + 0.05) /
                        (const Color(0xff211d24).computeLuminance() + 0.05)
                  : (const Color(0xfffff7f2).computeLuminance() + 0.05) /
                        (page.computeLuminance() + 0.05);
              expect(contrast, greaterThan(4.5));
              if (artifactPath != null) {
                await Directory(artifactPath).create(recursive: true);
                await File(
                  '$artifactPath/musii-lyrics-${options.format.name}.png',
                ).writeAsBytes(png);
              }
            } finally {
              image.dispose();
              codec.dispose();
              card.dispose();
            }
          }
        } finally {
          assets.dispose();
        }
      });
    },
  );
}
