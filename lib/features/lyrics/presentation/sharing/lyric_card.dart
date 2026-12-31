import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart';
import 'package:intl/intl.dart' show Bidi;

import '../../../library/presentation/widgets/album_artwork.dart';
import '../../domain/entities/lyric_image_options.dart';
import '../../domain/services/lyric_image_selection.dart';
import '../widgets/lyrics_artwork_backdrop.dart';

class LyricCardAssets {
  const LyricCardAssets(this.artwork, this.palette);

  static const fallback = LyricCardAssets(null, LyricsArtworkPalette.fallback);

  final ImageInfo? artwork;
  final LyricsArtworkPalette palette;

  static Future<LyricCardAssets> load(
    String? authorizedPath,
    ImageConfiguration configuration,
  ) async {
    final provider = trackArtworkImage(authorizedPath, null);
    if (provider == null) return fallback;
    final stream = ResizeImage(
      provider,
      width: 540,
      height: 540,
      policy: ResizeImagePolicy.fit,
      allowUpscaling: false,
    ).resolve(configuration);
    final first = Completer<ImageInfo?>();
    final listener = ImageStreamListener(
      (info, _) => first.isCompleted ? info.dispose() : first.complete(info),
      onError: (_, _) {
        if (!first.isCompleted) first.complete(null);
      },
    );
    stream.addListener(listener);
    final ImageInfo? info;
    try {
      info = await first.future.timeout(
        const Duration(seconds: 3),
        onTimeout: () => null,
      );
    } finally {
      stream.removeListener(listener);
    }
    if (info == null) return fallback;
    try {
      final palette = await LyricsArtworkPalette.fromImage(info.image);
      return LyricCardAssets(info, palette ?? LyricsArtworkPalette.fallback);
    } catch (_) {
      info.dispose();
      return fallback;
    }
  }

  void dispose() => artwork?.dispose();
}

class LyricCardSpec {
  const LyricCardSpec(this.excerpt, this.options, this.assets, this.locale);

  final LyricImageExcerpt excerpt;
  final LyricImageOptions options;
  final LyricCardAssets assets;
  final Locale locale;
}

class LyricCardCreditsDoNotFit implements Exception {
  const LyricCardCreditsDoNotFit();
}

const _thumbnailSize = 124.0;
const _thumbnailSpace = 150.0;
const _brandWidth = 120.0;
const _brandGap = 24.0;

/// A single recorded card at export coordinates. The preview scales the
/// recording and PNG encoding rasterizes that same recording at native size.
class LyricCard {
  LyricCard._(
    this.picture,
    this.size,
    this.fontSize,
    this.lyricBounds,
    this.footerBounds,
  );

  final ui.Picture picture;
  final Size size;
  final double fontSize;
  final Rect lyricBounds;
  final Rect footerBounds;

  static LyricCard? layout(LyricCardSpec spec) {
    final options = spec.options;
    final height = options.format.height.toDouble();
    const width = 1080.0;
    const margin = 78.0;
    const contentWidth = width - 2 * margin;
    final story = options.format == LyricImageFormat.story;
    final bottom = story ? 250.0 : 78.0;
    final minimal = options.style == LyricImageStyle.minimal;
    final light = minimal && options.light;
    final foreground = light
        ? const Color(0xff211d24)
        : const Color(0xfffff7f2);
    final secondary = light ? const Color(0xff514752) : const Color(0xffeee1e6);
    final timing = options.style == LyricImageStyle.nowPlaying
        ? spec.excerpt.timing
        : null;
    final creditWidth =
        contentWidth -
        (options.thumbnail ? _thumbnailSpace : 0) -
        _brandWidth -
        _brandGap;
    final credits = _CardCredits.measure(
      spec,
      creditWidth,
      height * 0.28,
      foreground,
      secondary,
    );
    final footerHeight = credits.height + (timing == null ? 0 : 84);
    final footer = Rect.fromLTWH(
      margin,
      height - bottom - footerHeight,
      contentWidth,
      footerHeight,
    );
    final lyrics = Rect.fromLTRB(
      margin,
      story ? 250 : 88,
      width - margin,
      footer.top - 57,
    );
    final maxSize = switch (spec.excerpt.lineCount) {
      1 => 106,
      2 => 94,
      3 => 78,
      _ => 69,
    };
    const minSize = 36;
    _MeasuredLyrics? measured;
    try {
      var low = minSize;
      var high = maxSize;
      while (low <= high) {
        final fontSize = (low + high) ~/ 2;
        final candidate = _MeasuredLyrics(
          spec,
          lyrics,
          fontSize.toDouble(),
          foreground,
        );
        if (candidate.fits) {
          measured?.dispose();
          measured = candidate;
          low = fontSize + 1;
        } else {
          candidate.dispose();
          high = fontSize - 1;
        }
      }
      if (measured == null) return null;
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder, Rect.fromLTWH(0, 0, width, height));
      try {
        _background(
          canvas,
          Size(width, height),
          spec,
          minimal: minimal,
          light: light,
        );
        final top = lyrics.top + (lyrics.height - measured.height) / 2;
        measured.paint(canvas, Offset(lyrics.left, top));
        _footer(canvas, footer, spec, credits, foreground, secondary, timing);
        return LyricCard._(
          recorder.endRecording(),
          Size(width, height),
          measured.fontSize,
          Rect.fromLTWH(lyrics.left, top, lyrics.width, measured.height),
          footer,
        );
      } catch (_) {
        if (recorder.isRecording) recorder.endRecording().dispose();
        rethrow;
      }
    } finally {
      measured?.dispose();
      credits.dispose();
    }
  }

  Future<Uint8List?> encodePng() async {
    final image = await picture.toImage(
      size.width.toInt(),
      size.height.toInt(),
    );
    try {
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      return data?.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
    } finally {
      image.dispose();
    }
  }

  void dispose() => picture.dispose();
}

TextPainter _text(
  String text, {
  required Locale locale,
  required double size,
  required Color color,
  required double width,
  FontWeight weight = FontWeight.w600,
  int? maxLines,
}) => TextPainter(
  text: TextSpan(
    text: text,
    style: TextStyle(
      color: color,
      fontFamily: 'Roboto',
      fontSize: size,
      fontWeight: weight,
      height: 1.16,
    ),
  ),
  textAlign: TextAlign.left,
  textDirection: Bidi.startsWithRtl(text)
      ? TextDirection.rtl
      : TextDirection.ltr,
  locale: locale,
  maxLines: maxLines,
  ellipsis: maxLines == null ? null : '…',
)..layout(maxWidth: width);

class _CardCredits {
  _CardCredits(this.title, this.artist);

  final TextPainter title;
  final TextPainter? artist;
  static const _creditGap = 8.0;

  double get _textHeight =>
      title.height + (artist == null ? 0 : _creditGap + artist!.height);
  double get height => math.max(_thumbnailSize, _textHeight + 26);
  double get _widest => [
    ...title.computeLineMetrics(),
    ...?artist?.computeLineMetrics(),
  ].fold(0, (width, line) => math.max(width, line.width));

  static _CardCredits measure(
    LyricCardSpec spec,
    double width,
    double heightLimit,
    Color foreground,
    Color secondary,
  ) {
    final track = spec.excerpt.snapshot.track;
    final requireFull = spec.excerpt.requiresFullCredits;
    final artist = track.artistName;
    for (final scale in [1.0, 0.88, 0.8]) {
      final titleText = _text(
        track.title,
        locale: spec.locale,
        size: 41 * scale,
        color: foreground,
        width: width,
        weight: FontWeight.w700,
        maxLines: requireFull ? null : 1,
      );
      final artistText = artist == null || artist.trim().isEmpty
          ? null
          : _text(
              artist,
              locale: spec.locale,
              size: 32 * scale,
              color: secondary,
              width: width,
              maxLines: requireFull ? null : 1,
            );
      final credits = _CardCredits(titleText, artistText);
      if (!requireFull ||
          credits.height <= heightLimit && credits._widest <= width + 0.1) {
        return credits;
      }
      credits.dispose();
    }
    throw const LyricCardCreditsDoNotFit();
  }

  void paint(Canvas canvas, Offset origin) {
    final top = origin.translate(0, (height - _textHeight) / 2);
    title.paint(canvas, top);
    artist?.paint(canvas, top.translate(0, title.height + _creditGap));
  }

  void dispose() {
    title.dispose();
    artist?.dispose();
  }
}

class _MeasuredLyrics {
  _MeasuredLyrics(LyricCardSpec spec, Rect area, this.fontSize, Color color) {
    for (final line in spec.excerpt.lines) {
      if (line.trim().isEmpty) {
        height += fontSize * 0.55;
        continue;
      }
      final painter = _text(
        line,
        locale: spec.locale,
        size: fontSize,
        color: color,
        width: area.width,
        weight: FontWeight.w700,
      );
      _rows.add((painter: painter, top: height));
      height += painter.height + fontSize * 0.16;
      if (height > area.height + fontSize * 0.16 ||
          painter.computeLineMetrics().any(
            (line) => line.width > area.width + 0.1,
          )) {
        return;
      }
    }
    height -= fontSize * 0.16;
    fits = height <= area.height;
  }

  final double fontSize;
  final _rows = <({TextPainter painter, double top})>[];
  double height = 0;
  bool fits = false;

  void paint(Canvas canvas, Offset origin) {
    for (final row in _rows) {
      row.painter.paint(canvas, origin.translate(0, row.top));
    }
  }

  void dispose() {
    for (final row in _rows) {
      row.painter.dispose();
    }
  }
}

LyricsArtworkPalette lyricImagePalette(
  LyricImagePalette choice,
  LyricCardAssets assets,
) => switch (choice) {
  LyricImagePalette.album => assets.palette,
  LyricImagePalette.indigo => const LyricsArtworkPalette(
    Color(0xff131735),
    Color(0xff282554),
    Color(0xff504c99),
  ),
  LyricImagePalette.forest => const LyricsArtworkPalette(
    Color(0xff102621),
    Color(0xff20413d),
    Color(0xff377365),
  ),
  LyricImagePalette.plum => const LyricsArtworkPalette(
    Color(0xff281a32),
    Color(0xff432644),
    Color(0xff7a466e),
  ),
};

void _background(
  Canvas canvas,
  Size size,
  LyricCardSpec spec, {
  required bool minimal,
  required bool light,
}) {
  final rect = Offset.zero & size;
  if (minimal) {
    canvas.drawRect(
      rect,
      Paint()
        ..color = light ? const Color(0xfff7f1e9) : const Color(0xff242127),
    );
    return;
  }

  final palette = lyricImagePalette(spec.options.palette, spec.assets);
  canvas.drawRect(
    rect,
    Paint()
      ..shader = LinearGradient(
        begin: Alignment.topRight,
        end: Alignment.bottomLeft,
        colors: [palette.base, palette.midtone, palette.base],
      ).createShader(rect),
  );

  final artwork = spec.assets.artwork?.image;
  if (artwork != null && spec.options.style == LyricImageStyle.artwork) {
    canvas.save();
    canvas.clipRect(rect);
    _cover(
      canvas,
      artwork,
      rect.inflate(35),
      Paint()
        ..filterQuality = FilterQuality.medium
        ..imageFilter = ui.ImageFilter.blur(sigmaX: 13, sigmaY: 13),
    );
    canvas.restore();
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xb8000000), Color(0xb3000000), Color(0xe3000000)],
        ).createShader(rect),
    );
    return;
  }

  void bloom(Offset center, double x, double y, double alpha) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(-0.48);
    canvas.scale(x, y);
    canvas.drawCircle(
      Offset.zero,
      1,
      Paint()
        ..shader = ui.Gradient.radial(Offset.zero, 1, [
          palette.accent.withValues(alpha: alpha),
          palette.accent.withValues(alpha: 0),
        ]),
    );
    canvas.restore();
  }

  bloom(Offset(size.width * 0.83, size.height * 0.22), 780, 380, 0.72);
  bloom(Offset(size.width * 0.14, size.height * 0.67), 740, 335, 0.52);
  canvas.drawRect(rect, Paint()..color = const Color(0x26000000));
}

void _cover(Canvas canvas, ui.Image image, Rect dest, Paint paint) {
  final sourceSize = Size(image.width.toDouble(), image.height.toDouble());
  final fitted = applyBoxFit(BoxFit.cover, sourceSize, dest.size);
  canvas.drawImageRect(
    image,
    Alignment.center.inscribe(fitted.source, Offset.zero & sourceSize),
    dest,
    paint,
  );
}

void _footer(
  Canvas canvas,
  Rect area,
  LyricCardSpec spec,
  _CardCredits credits,
  Color foreground,
  Color secondary,
  ({int positionMs, int durationMs})? timing,
) {
  final track = spec.excerpt.snapshot.track;
  final locale = spec.locale;
  final options = spec.options;
  final metadataTop = area.bottom - credits.height;
  final metadataCenter = area.bottom - credits.height / 2;
  var x = area.left;
  if (options.thumbnail) {
    final tile = RRect.fromRectAndRadius(
      Rect.fromLTWH(
        x,
        metadataCenter - _thumbnailSize / 2,
        _thumbnailSize,
        _thumbnailSize,
      ),
      const Radius.circular(21),
    );
    final artwork = spec.assets.artwork?.image;
    if (artwork != null) {
      canvas.save();
      canvas.clipRRect(tile);
      _cover(
        canvas,
        artwork,
        tile.outerRect,
        Paint()..filterQuality = FilterQuality.medium,
      );
      canvas.restore();
    } else {
      canvas.drawRRect(
        tile,
        Paint()
          ..color = lyricImagePalette(options.palette, spec.assets).midtone,
      );
      final title = track.title.trim();
      final initial = _text(
        title.isEmpty ? '♫' : title.characters.first.toUpperCase(),
        locale: locale,
        size: 46,
        color: const Color(0xfffff7f2),
        width: 108,
        maxLines: 1,
      );
      try {
        initial.paint(
          canvas,
          tile.center - Offset(initial.width / 2, initial.height / 2),
        );
      } finally {
        initial.dispose();
      }
    }
    x += _thumbnailSpace;
  }

  void label(
    String value,
    Offset offset,
    double size,
    double width, {
    Color? color,
    FontWeight weight = FontWeight.w600,
  }) {
    final painter = _text(
      value,
      locale: locale,
      color: color ?? foreground,
      size: size,
      width: width,
      weight: weight,
      maxLines: 1,
    );
    try {
      painter.paint(canvas, offset);
    } finally {
      painter.dispose();
    }
  }

  credits.paint(canvas, Offset(x, metadataTop));
  label(
    'Musii',
    Offset(area.right - _brandWidth, metadataCenter - 22),
    42,
    _brandWidth,
    weight: FontWeight.w800,
  );

  if (timing == null) return;
  final trackBar = RRect.fromRectAndRadius(
    Rect.fromLTWH(area.left, area.top, area.width, 5),
    const Radius.circular(3),
  );
  canvas.drawRRect(
    trackBar,
    Paint()..color = secondary.withValues(alpha: 0.32),
  );
  final progress = timing.positionMs / timing.durationMs;
  if (progress > 0) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(
          area.left,
          area.top,
          math.max(1, progress * area.width),
          5,
        ),
        const Radius.circular(3),
      ),
      Paint()..color = foreground,
    );
  }
  label(
    '${_time(timing.positionMs)} / ${_time(timing.durationMs)}',
    Offset(area.left, area.top + 18),
    27,
    area.width,
    color: secondary,
  );
}

String _time(int ms) {
  final seconds = ms ~/ 1000;
  final minutes = seconds ~/ 60;
  return '$minutes:${(seconds % 60).toString().padLeft(2, '0')}';
}

class LyricCardPainter extends CustomPainter {
  const LyricCardPainter(this.card);
  final LyricCard card;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / card.size.width, size.height / card.size.height);
    canvas.drawPicture(card.picture);
    canvas.restore();
  }

  @override
  bool shouldRepaint(LyricCardPainter oldDelegate) => oldDelegate.card != card;
}
