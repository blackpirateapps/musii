import 'dart:ui';

import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/bootstrap/providers.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../jam/presentation/jam_providers.dart';
import '../../../library/presentation/widgets/album_artwork.dart';
import '../pages/now_playing_page.dart';
import '../../../cache/presentation/track_title.dart';

class MiniPlayer extends ConsumerWidget {
  const MiniPlayer({super.key});

  static double bottomClearance(
    BuildContext context, {
    required bool hasTrack,
  }) =>
      MediaQuery.viewPaddingOf(context).bottom +
      AppLayout.tabBarHeight +
      (hasTrack ? _dockHeight(context) : 0) +
      AppSpacing.sm;

  static double _dockHeight(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    final metadataHeight = 1 + (scaler.scale(14) + scaler.scale(12)) * 1.4;
    // The row contains controls, two single-line labels, and a square cover.
    return 8 + 12 + 1 + (metadataHeight < 44 ? 44 : metadataHeight);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Only rebuild when the track, play state, or buffering changes
    final track = ref.watch(
      playerStateProvider.select((s) => s.value?.currentTrack),
    );
    final isPlaying = ref.watch(
      playerStateProvider.select((s) => s.value?.isPlaying ?? false),
    );
    final isBuffering = ref.watch(
      playerStateProvider.select((s) => s.value?.isBuffering ?? false),
    );
    final hasLoadError = ref.watch(
      playerStateProvider.select((s) => s.value?.hasLoadError ?? false),
    );

    final jam = ref.watch(jamControlsProvider).value;
    final controls = jam?.joined != true || jam!.transport;
    final locallySuspended = jam?.suspended ?? false;
    final canRetry = hasLoadError && jam?.localRetry == true;
    final playPending = ref.watch(
      jamPlaybackFeedbackProvider.select(
        (value) => value.value?.playPending ?? false,
      ),
    );

    if (track == null) {
      return const SizedBox.shrink();
    }

    final isDark = CupertinoTheme.brightnessOf(context) == Brightness.dark;

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xE51C1C1E) : const Color(0xE5F2F2F7),
        borderRadius: BorderRadius.circular(12.0),
        border: Border.all(
          color: isDark ? const Color(0x1AFFFFFF) : const Color(0x0F000000),
          width: 0.5,
        ),
        boxShadow: [
          BoxShadow(
            color: CupertinoColors.black.withOpacity(isDark ? 0.4 : 0.08),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12.0),
        child: RepaintBoundary(
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 20.0, sigmaY: 20.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CupertinoButton(
                  padding: EdgeInsets.zero,
                  minSize: 0,
                  onPressed: () {
                    Navigator.of(context, rootNavigator: true).push(
                      CupertinoPageRoute(
                        fullscreenDialog: true,
                        builder: (_) => const NowPlayingPage(),
                      ),
                    );
                  },
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(8.0, 6.0, 12.0, 6.0),
                    child: Row(
                      children: [
                        Hero(
                          tag: 'current_artwork_${track.id}',
                          child: AlbumArtwork(
                            artworkPath: track.artworkPath,
                            artworkUrl: track.artworkUrl,
                            title: track.title,
                            artist: track.artistName,
                            size: 44,
                            borderRadius: AppRadii.small - 4,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              TrackTitle(
                                track: track,
                                maxLines: 1,
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  letterSpacing: -0.2,
                                  color: isDark
                                      ? CupertinoColors.white
                                      : CupertinoColors.black,
                                ),
                              ),
                              const SizedBox(height: 1),
                              Text(
                                track.artistName ?? 'Unknown Artist',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w400,
                                  color: isDark
                                      ? CupertinoColors.white.withOpacity(0.6)
                                      : CupertinoColors.black.withOpacity(0.6),
                                ),
                              ),
                            ],
                          ),
                        ),
                        // Play/Pause Button
                        CupertinoButton(
                          padding: EdgeInsets.zero,
                          minimumSize: const Size.square(44),
                          onPressed:
                              playPending ||
                                  !(controls || locallySuspended || canRetry)
                              ? null
                              : () {
                                  if (locallySuspended) {
                                    ref
                                        .read(jamControllerProvider)
                                        ?.resumeLocally();
                                  } else if (isPlaying) {
                                    ref
                                        .read(playbackRepositoryProvider)
                                        .pause();
                                  } else {
                                    ref
                                        .read(playbackRepositoryProvider)
                                        .resume();
                                  }
                                },
                          child: Semantics(
                            label: playPending
                                ? 'Starting Jam playback'
                                : isPlaying
                                ? 'Pause'
                                : 'Play',
                            excludeSemantics: true,
                            child: isBuffering || playPending
                                ? CupertinoActivityIndicator(
                                    radius: 8,
                                    color: isDark
                                        ? CupertinoColors.white
                                        : CupertinoColors.black,
                                  )
                                : Icon(
                                    isPlaying
                                        ? CupertinoIcons.pause_fill
                                        : CupertinoIcons.play_fill,
                                    size: 20,
                                    color: isDark
                                        ? CupertinoColors.white
                                        : CupertinoColors.black,
                                  ),
                          ),
                        ),
                        // Next Track Button
                        CupertinoButton(
                          padding: EdgeInsets.zero,
                          minimumSize: const Size.square(44),
                          onPressed: !controls
                              ? null
                              : () {
                                  ref
                                      .read(playbackRepositoryProvider)
                                      .skipToNext();
                                },
                          child: Semantics(
                            label: 'Next track',
                            excludeSemantics: true,
                            child: Icon(
                              CupertinoIcons.forward_fill,
                              size: 20,
                              color: isDark
                                  ? CupertinoColors.white
                                  : CupertinoColors.black,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                // Hairline Progress Bar — isolated in its own Consumer
                const _MiniPlayerProgressBar(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Isolated progress bar that watches the high-frequency position stream.
/// Only this 1px bar rebuilds on position ticks — not the entire MiniPlayer.
class _MiniPlayerProgressBar extends ConsumerWidget {
  const _MiniPlayerProgressBar();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pos = ref.watch(playbackPositionProvider);
    final dur = ref.watch(
      playerStateProvider.select((s) => s.value?.duration ?? Duration.zero),
    );
    final progress = (dur.inMilliseconds > 0)
        ? (pos.inMilliseconds / dur.inMilliseconds).clamp(0.0, 1.0)
        : 0.0;

    return SizedBox(
      height: 1.0,
      child: LinearProgressIndicator(
        value: progress,
        backgroundColor: CupertinoColors.transparent,
        valueColor: const AlwaysStoppedAnimation<Color>(
          CupertinoColors.systemPink,
        ),
      ),
    );
  }
}

class LinearProgressIndicator extends StatelessWidget {
  final double value;
  final Color backgroundColor;
  final Animation<Color> valueColor;

  const LinearProgressIndicator({
    super.key,
    required this.value,
    required this.backgroundColor,
    required this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return Stack(
          children: [
            Container(color: backgroundColor),
            Container(
              width: constraints.maxWidth * value,
              color: valueColor.value,
            ),
          ],
        );
      },
    );
  }
}
