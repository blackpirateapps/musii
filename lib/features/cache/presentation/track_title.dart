import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../library/domain/entities/music_entities.dart';
import 'local_audio_availability.dart';

class TrackTitle extends StatelessWidget {
  const TrackTitle({
    super.key,
    this.track,
    this.title,
    this.trackId,
    this.style,
    this.maxLines = 1,
    this.semanticsLabel,
    this.textAlign,
    this.cachedColor,
  }) : assert(track != null || title != null);

  final Track? track;
  final String? title;
  final String? trackId;
  final TextStyle? style;
  final int maxLines;
  final String? semanticsLabel;
  final TextAlign? textAlign;
  final Color? cachedColor;

  @override
  Widget build(BuildContext context) {
    final label = Text(
      title ?? track!.title,
      style: style,
      maxLines: maxLines,
      overflow: TextOverflow.ellipsis,
      semanticsLabel: semanticsLabel,
      textAlign: textAlign,
    );
    final id = track?.id ?? trackId;
    if (id == null) return label;
    final fallback = switch (track) {
      Track(isCached: true, isPinnedOffline: true) =>
        LocalAudioAvailability.downloaded,
      Track(isCached: true) => LocalAudioAvailability.cached,
      _ => null,
    };
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(child: label),
        _TrackAvailabilityBadge(
          trackId: id,
          fallback: fallback,
          cachedColor: cachedColor,
        ),
      ],
    );
  }
}

class _TrackAvailabilityBadge extends ConsumerWidget {
  const _TrackAvailabilityBadge({
    required this.trackId,
    required this.fallback,
    this.cachedColor,
  });

  final String trackId;
  final LocalAudioAvailability? fallback;
  final Color? cachedColor;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final availability = ref.watch(
      localAudioAvailabilityProvider.select((states) {
        final tracks = states.value;
        return tracks == null ? fallback : tracks[trackId];
      }),
    );
    if (availability == null) return const SizedBox.shrink();

    final downloaded = availability == LocalAudioAvailability.downloaded;
    return Padding(
      padding: const EdgeInsetsDirectional.only(start: 5),
      child: Icon(
        downloaded
            ? CupertinoIcons.arrow_down_circle_fill
            : CupertinoIcons.bolt_circle,
        size: 14,
        color: downloaded
            ? CupertinoColors.activeGreen.resolveFrom(context)
            : cachedColor ??
                  CupertinoColors.secondaryLabel.resolveFrom(context),
        semanticLabel: downloaded ? 'Downloaded' : 'Cached',
      ),
    );
  }
}
