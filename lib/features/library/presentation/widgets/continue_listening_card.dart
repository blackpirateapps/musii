import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart'
    show
        Material,
        MaterialType,
        RoundSliderOverlayShape,
        RoundSliderThumbShape,
        RoundedRectSliderTrackShape,
        Slider,
        SliderTheme,
        SliderThemeData;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/bootstrap/providers.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../playback/presentation/pages/now_playing_page.dart';
import '../../domain/entities/music_entities.dart';
import 'album_artwork.dart';
import 'home_surfaces.dart';

class ContinueListeningCard extends ConsumerWidget {
  const ContinueListeningCard({
    super.key,
    required this.track,
    required this.sourceLabel,
    this.savedPosition,
  });

  final Track track;
  final String sourceLabel;
  final Duration? savedPosition;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (isCurrent, isPlaying, isBuffering, failed) = ref.watch(
      playerStateProvider.select((state) {
        final player = state.value;
        final current = player?.currentTrack?.id == track.id;
        return (
          current,
          current && player!.isPlaying,
          current && player!.isBuffering,
          current && player!.hasLoadError,
        );
      }),
    );
    final accent = CupertinoTheme.of(context).primaryColor;
    final secondary = homeSecondaryColor(context);
    final format = track.format?.trim();
    final source = [
      sourceLabel,
      if (format != null && format.isNotEmpty) format.toUpperCase(),
      if (track.bitrate case final bitrate? when bitrate > 0) '$bitrate kbps',
    ].join(' · ');

    Future<void> toggle() {
      final playback = ref.read(playbackRepositoryProvider);
      if (!isCurrent) {
        return playback.playTrack(
          track,
          initialPosition: savedPosition ?? Duration.zero,
        );
      }
      return isPlaying ? playback.pause() : playback.resume();
    }

    return HomeSurface(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.sm,
          AppSpacing.sm,
          AppSpacing.sm,
          AppSpacing.xs,
        ),
        child: Column(
          children: [
            LayoutBuilder(
              builder: (context, constraints) {
                final textSize = MediaQuery.textScalerOf(context).scale(17);
                final stackControls = constraints.maxWidth < textSize * 10;
                final artSize =
                    (constraints.maxWidth * (stackControls ? 0.22 : 0.30))
                        .clamp(54.0, 102.0);
                final metadata = CupertinoButton(
                  padding: EdgeInsets.zero,
                  onPressed: () {
                    if (!isCurrent) toggle();
                    Navigator.of(context, rootNavigator: true).push(
                      CupertinoPageRoute<void>(
                        fullscreenDialog: true,
                        builder: (_) => const NowPlayingPage(),
                      ),
                    );
                  },
                  child: Row(
                    children: [
                      ExcludeSemantics(
                        child: AlbumArtwork(
                          artworkPath: track.artworkPath,
                          artworkUrl: track.artworkUrl,
                          title: track.title,
                          artist: track.artistName,
                          size: artSize,
                          borderRadius: AppRadii.card,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              track.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                                color: CupertinoColors.label.resolveFrom(
                                  context,
                                ),
                              ),
                            ),
                            for (final text in [
                              track.artistName,
                              track.albumName,
                              source,
                            ])
                              if (text != null && text.isNotEmpty)
                                Text(
                                  text,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: secondary,
                                  ),
                                ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
                final play = HomeIconButton(
                  label: isPlaying
                      ? 'Pause ${track.title}'
                      : '${failed ? 'Retry' : 'Play'} ${track.title}',
                  onPressed: toggle,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: accent,
                      shape: BoxShape.circle,
                    ),
                    child: SizedBox.square(
                      dimension: 46,
                      child: Center(
                        child: isBuffering
                            ? const CupertinoActivityIndicator(
                                color: CupertinoColors.white,
                              )
                            : Icon(
                                isPlaying
                                    ? CupertinoIcons.pause_fill
                                    : CupertinoIcons.play_fill,
                                size: 21,
                                color: CupertinoColors.white,
                              ),
                      ),
                    ),
                  ),
                );
                if (stackControls) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      metadata,
                      Align(
                        alignment: AlignmentDirectional.centerEnd,
                        child: play,
                      ),
                    ],
                  );
                }
                return Row(
                  children: [
                    Expanded(child: metadata),
                    const SizedBox(width: AppSpacing.xs),
                    play,
                  ],
                );
              },
            ),
            _ContinueListeningScrubber(
              key: ValueKey(track.id),
              track: track,
              isCurrent: isCurrent,
              savedPosition: savedPosition,
            ),
          ],
        ),
      ),
    );
  }
}

class _ContinueListeningScrubber extends ConsumerStatefulWidget {
  const _ContinueListeningScrubber({
    super.key,
    required this.track,
    required this.isCurrent,
    required this.savedPosition,
  });

  final Track track;
  final bool isCurrent;
  final Duration? savedPosition;

  @override
  ConsumerState<_ContinueListeningScrubber> createState() =>
      _ContinueListeningScrubberState();
}

class _ContinueListeningScrubberState
    extends ConsumerState<_ContinueListeningScrubber> {
  double? _dragValue;

  void _seek(double value, Duration duration) {
    final state = ref.read(playerStateProvider).value;
    if (state?.currentTrack?.id != widget.track.id || state?.canSeek != true) {
      return;
    }
    ref
        .read(playbackRepositoryProvider)
        .seek(
          Duration(milliseconds: (value * duration.inMilliseconds).round()),
        );
  }

  String _format(Duration duration) =>
      '${duration.inMinutes}:${(duration.inSeconds % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final (liveDuration, canSeek) = widget.isCurrent
        ? ref.watch(
            playerStateProvider.select(
              (state) => (state.value?.duration, state.value?.canSeek ?? false),
            ),
          )
        : (null, false);
    final duration = liveDuration != null && liveDuration > Duration.zero
        ? liveDuration
        : Duration(milliseconds: widget.track.durationMs);
    final position = widget.isCurrent
        ? ref.watch(playbackPositionProvider)
        : widget.savedPosition;
    final knownDuration = duration > Duration.zero;
    final elapsed = position ?? Duration.zero;
    final progress = knownDuration
        ? (elapsed.inMilliseconds / duration.inMilliseconds).clamp(0.0, 1.0)
        : 0.0;
    final remaining = duration - elapsed;
    final accent = CupertinoTheme.of(context).primaryColor;
    final rail = CupertinoColors.separator.resolveFrom(context);
    final timeStyle = TextStyle(
      fontSize: 12,
      color: homeSecondaryColor(context),
    );

    final times = Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(_format(elapsed), style: timeStyle),
        if (knownDuration)
          Text(
            '-${_format(remaining.isNegative ? Duration.zero : remaining)}',
            style: timeStyle,
          ),
      ],
    );
    if (!knownDuration) {
      return position == null ? const SizedBox.shrink() : times;
    }
    if (!canSeek) {
      return Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.xxs),
            child: SizedBox(
              height: 3,
              width: double.infinity,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: rail,
                  borderRadius: AppRadii.smallRadius,
                ),
                child: FractionallySizedBox(
                  widthFactor: progress,
                  alignment: AlignmentDirectional.centerStart,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: accent,
                      borderRadius: AppRadii.smallRadius,
                    ),
                  ),
                ),
              ),
            ),
          ),
          times,
        ],
      );
    }
    final slider = SizedBox(
      width: double.infinity,
      height: 44,
      child: Material(
        type: MaterialType.transparency,
        child: SliderTheme(
          data: SliderThemeData(
            trackHeight: 3,
            trackShape: const RoundedRectSliderTrackShape(),
            thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 4.5),
            overlayShape: const RoundSliderOverlayShape(overlayRadius: 12),
            activeTrackColor: accent,
            inactiveTrackColor: rail,
            thumbColor: CupertinoColors.label.resolveFrom(context),
            overlayColor: accent.withValues(alpha: 0.15),
          ),
          child: Semantics(
            label: 'Playback position',
            child: Slider(
              value: _dragValue ?? progress,
              semanticFormatterCallback: (value) => _format(
                Duration(
                  milliseconds: (value * duration.inMilliseconds).round(),
                ),
              ),
              onChangeStart: (value) => setState(() => _dragValue = value),
              onChanged: (value) {
                if (_dragValue == null) {
                  _seek(value, duration);
                } else {
                  setState(() => _dragValue = value);
                }
              },
              onChangeEnd: (value) {
                setState(() => _dragValue = null);
                _seek(value, duration);
              },
            ),
          ),
        ),
      ),
    );
    if (MediaQuery.textScalerOf(context).scale(12) > 15) {
      return Column(children: [slider, times]);
    }
    return Stack(
      children: [
        slider,
        PositionedDirectional(
          start: 0,
          end: 0,
          bottom: 0,
          child: IgnorePointer(child: times),
        ),
      ],
    );
  }
}
