import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart';

import '../../../../core/filesystem/app_file_system.dart';
import '../../../library/domain/entities/music_entities.dart';
import '../../../library/presentation/widgets/album_artwork.dart';

class LyricsArtworkPalette {
  const LyricsArtworkPalette(this.base, this.midtone, this.accent);

  static const fallback = LyricsArtworkPalette(
    Color(0xff131a39),
    Color(0xff302049),
    Color(0xff844953),
  );

  final Color base;
  final Color midtone;
  final Color accent;

  static Future<LyricsArtworkPalette?> fromImage(ui.Image source) async {
    const size = 32;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.drawImageRect(
      source,
      Rect.fromLTWH(0, 0, source.width.toDouble(), source.height.toDouble()),
      Rect.fromLTWH(0, 0, size.toDouble(), size.toDouble()),
      Paint()..filterQuality = ui.FilterQuality.medium,
    );
    final picture = recorder.endRecording();
    final ui.Image pixels;
    try {
      pixels = await picture.toImage(size, size);
    } finally {
      picture.dispose();
    }
    try {
      final bytes = await pixels.toByteData(
        format: ui.ImageByteFormat.rawStraightRgba,
      );
      return bytes == null ? null : fromPixels(bytes);
    } finally {
      pixels.dispose();
    }
  }

  static LyricsArtworkPalette? fromPixels(ByteData pixels) {
    final colors = <int, ({int count, int red, int green, int blue})>{};
    for (var index = 0; index + 3 < pixels.lengthInBytes; index += 4) {
      if (pixels.getUint8(index + 3) < 128) continue;
      final r = pixels.getUint8(index);
      final g = pixels.getUint8(index + 1);
      final b = pixels.getUint8(index + 2);
      final key = (r >> 5) << 6 | (g >> 5) << 3 | (b >> 5);
      final bucket = colors[key] ?? (count: 0, red: 0, green: 0, blue: 0);
      colors[key] = (
        count: bucket.count + 1,
        red: bucket.red + r,
        green: bucket.green + g,
        blue: bucket.blue + b,
      );
    }
    if (colors.isEmpty) return null;

    final swatches = colors.entries.toList()
      ..sort((a, b) {
        final count = b.value.count.compareTo(a.value.count);
        return count == 0 ? a.key.compareTo(b.key) : count;
      });
    HSLColor hue(int index) {
      final color = swatches[index].value;
      return HSLColor.fromColor(
        Color.fromARGB(
          255,
          color.red ~/ color.count,
          color.green ~/ color.count,
          color.blue ~/ color.count,
        ),
      );
    }

    final primary = hue(0);
    var secondary = primary;
    var bestScore = 0.0;
    for (var index = 1; index < swatches.length; index++) {
      final candidate = hue(index);
      final score =
          swatches[index].value.count *
          (0.2 + candidate.saturation) *
          (0.2 + (candidate.hue - primary.hue).abs() / 360);
      if (score > bestScore) {
        secondary = candidate;
        bestScore = score;
      }
    }

    Color tone(HSLColor color, double lightness, double saturation) => color
        .withLightness(lightness)
        .withSaturation(color.saturation.clamp(0, saturation).toDouble())
        .toColor();

    return LyricsArtworkPalette(
      tone(primary, 0.13, 0.56),
      tone(secondary, 0.22, 0.60),
      tone(secondary, 0.36, 0.62),
    );
  }

  BoxDecoration get decoration => BoxDecoration(
    gradient: LinearGradient(
      begin: Alignment.topRight,
      end: Alignment.bottomLeft,
      colors: [base, midtone, base],
      stops: const [0.05, 0.55, 1],
    ),
  );

  BoxDecoration get wash => BoxDecoration(
    gradient: RadialGradient(
      center: const Alignment(-1.15, 0.62),
      radius: 1.13,
      colors: [
        accent.withValues(alpha: 0.82),
        accent.withValues(alpha: 0.42),
        accent.withValues(alpha: 0),
      ],
      stops: const [0, 0.42, 1],
    ),
  );
}

typedef _ArtworkKey = ({ImageProvider image, DateTime? revision});

class LyricsArtworkBackdrop extends StatelessWidget {
  const LyricsArtworkBackdrop({
    super.key,
    required this.track,
    required this.thumbnailSize,
  });

  final Track track;
  final double thumbnailSize;

  @override
  Widget build(BuildContext context) {
    final image = sizedTrackArtworkImage(
      context,
      track.artworkPath,
      track.artworkUrl,
      thumbnailSize,
    );
    if (image == null) {
      return const _PaletteSurface(palette: LyricsArtworkPalette.fallback);
    }
    // Drive and embedded artwork normally carry their revision in the file name.
    final artwork = (
      image: image,
      revision:
          track.artworkPath != null &&
              !AppFileSystem.isVersionedArtwork(track.artworkPath!)
          ? track.driveModifiedAt
          : null,
    );
    return _ArtworkPaletteView(key: ValueKey(artwork), artwork: artwork);
  }
}

class _ArtworkPaletteView extends StatefulWidget {
  const _ArtworkPaletteView({super.key, required this.artwork});

  final _ArtworkKey artwork;

  @override
  State<_ArtworkPaletteView> createState() => _ArtworkPaletteViewState();
}

class _PaletteRequest {
  final image = Completer<ImageInfo?>();
  late final Future<LyricsArtworkPalette?> palette;
  int listeners = 0;
}

class _ArtworkPaletteViewState extends State<_ArtworkPaletteView> {
  static final _cache = <_ArtworkKey, LyricsArtworkPalette>{};
  static final _pending = <_ArtworkKey, _PaletteRequest>{};
  LyricsArtworkPalette? _palette;
  _PaletteRequest? _request;
  bool _started = false;
  bool _crossfade = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    final key = widget.artwork;
    final cached = _cache.remove(key);
    if (cached != null) {
      _palette = cached;
      _cache[key] = cached;
      return;
    }
    final config = createLocalImageConfiguration(context);
    final request = _pending.putIfAbsent(key, () {
      final request = _PaletteRequest();
      request.palette = _load(key, request, config);
      return request;
    });
    request.listeners++;
    _request = request;
    unawaited(
      request.palette.then((palette) {
        if (!mounted) return;
        _request = null;
        if (palette == null) return;
        setState(() {
          _palette = palette;
          _crossfade = !MediaQuery.disableAnimationsOf(context);
        });
      }),
    );
  }

  @override
  void dispose() {
    final request = _request;
    final key = widget.artwork;
    if (request != null &&
        --request.listeners == 0 &&
        identical(_pending[key], request) &&
        !request.image.isCompleted) {
      _pending.remove(key);
      request.image.complete(null);
    }
    super.dispose();
  }

  static Future<LyricsArtworkPalette?> _load(
    _ArtworkKey key,
    _PaletteRequest request,
    ImageConfiguration config,
  ) async {
    try {
      final palette = await _extract(key.image, config, request.image);
      if (palette != null) {
        if (_cache.length >= 64) _cache.remove(_cache.keys.first);
        _cache[key] = palette;
      }
      return palette;
    } catch (_) {
      // Leave the fallback in place and allow later image retries.
      return null;
    } finally {
      if (identical(_pending[key], request)) _pending.remove(key);
    }
  }

  static Future<LyricsArtworkPalette?> _extract(
    ImageProvider image,
    ImageConfiguration config,
    Completer<ImageInfo?> result,
  ) async {
    final stream = image.resolve(config);
    final listener = ImageStreamListener(
      (info, _) {
        if (result.isCompleted) {
          info.dispose();
        } else {
          result.complete(info);
        }
      },
      onError: (error, stack) {
        if (!result.isCompleted) result.completeError(error, stack);
      },
    );
    stream.addListener(listener);
    final ImageInfo? info;
    try {
      info = await result.future;
    } finally {
      stream.removeListener(listener);
    }
    if (info == null) return null;
    try {
      return await LyricsArtworkPalette.fromImage(info.image);
    } finally {
      info.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = _palette;
    if (!_crossfade ||
        palette == null ||
        MediaQuery.disableAnimationsOf(context)) {
      return _PaletteSurface(palette: palette ?? LyricsArtworkPalette.fallback);
    }
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 240),
      builder: (context, opacity, child) => Stack(
        fit: StackFit.expand,
        children: [
          if (opacity < 1)
            const _PaletteSurface(palette: LyricsArtworkPalette.fallback),
          Opacity(opacity: opacity, child: child),
        ],
      ),
      child: _PaletteSurface(palette: palette),
    );
  }
}

class _PaletteSurface extends StatelessWidget {
  const _PaletteSurface({required this.palette});

  final LyricsArtworkPalette palette;

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: DecoratedBox(
      decoration: palette.decoration,
      child: DecoratedBox(decoration: palette.wash),
    ),
  );
}
