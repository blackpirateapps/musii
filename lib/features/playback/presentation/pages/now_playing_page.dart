import 'dart:async';
import 'dart:math';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart'
    show
        Material,
        MaterialType,
        Slider,
        SliderTheme,
        SliderThemeData,
        RoundSliderThumbShape,
        RoundSliderOverlayShape,
        RoundedRectSliderTrackShape;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/bootstrap/providers.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/logging/app_logger.dart';
import '../../../jam/presentation/jam_providers.dart';
import '../../../jam/presentation/jam_sheet.dart';
import '../../../library/presentation/widgets/album_artwork.dart';
import '../../../library/presentation/widgets/artwork_backdrop.dart';
import '../../../library/presentation/widgets/audio_info_sheet.dart';
import '../../../library/presentation/widgets/technical_badge.dart';
import '../../../library/presentation/widgets/track_overflow_sheet.dart';
import '../../../lyrics/presentation/pages/lyrics_sheet.dart';
import '../../../last_fm/presentation/providers/last_fm_providers.dart';
import '../../domain/entities/playback_state.dart';
import '../widgets/now_playing_inline_lyrics.dart';
import '../widgets/sleep_timer_sheet.dart';
import 'queue_page.dart';
import '../../../cache/presentation/track_title.dart';

class NowPlayingPage extends ConsumerStatefulWidget {
  const NowPlayingPage({super.key});

  @override
  ConsumerState<NowPlayingPage> createState() => _NowPlayingPageState();
}

class _NowPlayingPageState extends ConsumerState<NowPlayingPage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _dismissController;
  final _dragOffset = ValueNotifier(0.0);
  double _dismissStart = 0.0;

  @override
  void initState() {
    super.initState();
    _dismissController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 250),
    )..addListener(_updateDismissOffset);
  }

  @override
  void dispose() {
    _dismissController.dispose();
    _dragOffset.dispose();
    super.dispose();
  }

  void _onVerticalDragStart(DragStartDetails details) {
    _dismissController.stop();
  }

  void _onVerticalDragUpdate(DragUpdateDetails details) {
    _dragOffset.value = max(0.0, _dragOffset.value + details.delta.dy);
  }

  void _onVerticalDragEnd(DragEndDetails details) {
    final velocity = details.primaryVelocity ?? 0.0;

    // Swipe up to open queue when at top
    if (_dragOffset.value == 0.0 && velocity < -300) {
      showQueueSheet(context);
      return;
    }

    // Dismiss if pulled down past 120px or flicked downwards
    if (velocity > 300 || _dragOffset.value > 120) {
      Navigator.of(context).pop();
    } else {
      _animateBack();
    }
  }

  void _animateBack() {
    _dismissStart = _dragOffset.value;
    if (_dismissStart == 0.0) return;
    _dismissController.forward(from: 0);
  }

  void _updateDismissOffset() {
    final progress = Curves.easeOutCubic.transform(_dismissController.value);
    _dragOffset.value = _dismissStart * (1 - progress);
  }

  @override
  Widget build(BuildContext context) {
    // Selective watches: only rebuild when these specific fields change
    final track = ref.watch(currentTrackDetailsProvider).track;
    final jam = ref.watch(jamControlsProvider).value;
    final inJam = jam?.joined == true;
    final jamController = inJam ? ref.watch(jamControllerProvider) : null;
    final emptyJam = inJam && track == null;
    final locallySuspended = jam?.suspended ?? false;
    final sharedControls = !inJam || jam!.transport;
    final canChangePlaybackModes = !inJam || jam!.playbackModes;
    final feedback = ref.watch(jamPlaybackFeedbackProvider).value;
    final playPending = feedback?.playPending == true;
    final nextPending = feedback?.nextPending == true;
    final roomFeedback = feedback?.transport?.pending == true
        ? feedback!.transport
        : feedback?.catalog ?? feedback?.transport;
    final isPlaying = ref.watch(
      playerStateProvider.select((s) => s.value?.isPlaying ?? false),
    );
    final isBuffering = ref.watch(
      playerStateProvider.select((s) => s.value?.isBuffering ?? false),
    );
    final isLoadingTrack = ref.watch(
      playerStateProvider.select((s) => s.value?.isLoadingTrack ?? false),
    );
    final hasLoadError = ref.watch(
      playerStateProvider.select((s) => s.value?.hasLoadError ?? false),
    );
    final canTogglePlayback =
        locallySuspended ||
        (hasLoadError && jam?.localRetry == true) ||
        (sharedControls &&
            (!inJam ||
                isPlaying ||
                isLoadingTrack ||
                feedback?.canPlay == true));
    final loadErrorMessage = ref.watch(
      playerStateProvider.select((s) => s.value?.loadErrorMessage),
    );
    final playbackMessage = roomFeedback?.pending == true
        ? roomFeedback!.text
        : isLoadingTrack
        ? 'Loading audio…'
        : roomFeedback?.text ??
              (hasLoadError
                  ? loadErrorMessage ??
                        'Couldn’t start playback. Tap Play to retry.'
                  : null);
    final shuffleMode = ref.watch(
      playerStateProvider.select((s) => s.value?.shuffleMode ?? false),
    );
    final repeatMode = ref.watch(
      playerStateProvider.select(
        (s) => s.value?.repeatMode ?? AudioRepeatMode.off,
      ),
    );

    final mediaSize = MediaQuery.of(context).size;
    final screenWidth = mediaSize.width;
    final screenHeight = mediaSize.height;
    // Sized responsively to usable screen width and height
    final artworkSize = min(screenWidth * 0.64, screenHeight * 0.33);
    final isCompactScreen = screenHeight < 620;
    final isCurrentRoute = ModalRoute.isCurrentOf(context) ?? true;

    final isFavAsync = track != null
        ? ref.watch(isTrackFavoriteProvider(track.id))
        : const AsyncValue.data(false);
    final isFav = isFavAsync.value ?? false;
    final lastScrobbledTrack = ref.watch(lastScrobbledTrackProvider).value;

    return CupertinoPageScaffold(
      backgroundColor: CupertinoColors.black,
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onVerticalDragStart: _onVerticalDragStart,
        onVerticalDragUpdate: _onVerticalDragUpdate,
        onVerticalDragEnd: _onVerticalDragEnd,
        onVerticalDragCancel: _animateBack,
        child: ValueListenableBuilder<double>(
          valueListenable: _dragOffset,
          builder: (context, offset, child) =>
              Transform.translate(offset: Offset(0, offset), child: child),
          child: Stack(
            children: [
              const Positioned.fill(
                child: AnnotatedRegion<SystemUiOverlayStyle>(
                  value: SystemUiOverlayStyle.light,
                  child: SizedBox.expand(),
                ),
              ),
              Positioned.fill(
                child: emptyJam
                    ? const _EmptyJamBackdrop()
                    : ArtworkBackdrop(
                        artworkPath: track?.artworkPath,
                        artworkUrl: track?.artworkUrl,
                        overlay: const BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Color(0x40000000),
                              Color(0x99000000),
                              Color(0xB3000000),
                            ],
                          ),
                        ),
                      ),
              ),

              // 2. Main Content
              SafeArea(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    return SingleChildScrollView(
                      physics: const ClampingScrollPhysics(),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          minHeight: constraints.maxHeight,
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            // Top Bar: Down Chevron on Left, "Now Playing" Title Centered, Queue Button on Right
                            Padding(
                              padding: EdgeInsets.symmetric(
                                horizontal: AppSpacing.sm,
                                vertical: inJam
                                    ? AppSpacing.xxs
                                    : AppSpacing.xs,
                              ),
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  // Left: Dismiss Chevron
                                  CupertinoButton(
                                    padding: EdgeInsets.zero,
                                    minSize: 44,
                                    onPressed: () =>
                                        Navigator.of(context).pop(),
                                    child: const Icon(
                                      CupertinoIcons.chevron_down,
                                      semanticLabel: 'Minimize player',
                                      size: 24,
                                      color: CupertinoColors.white,
                                    ),
                                  ),

                                  // Center: "Now Playing" Title
                                  Expanded(
                                    child: Text(
                                      'Now Playing',
                                      textAlign: TextAlign.center,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: inJam ? 16 : 17,
                                        fontWeight: FontWeight.w600,
                                        letterSpacing: -0.4,
                                        color: CupertinoColors.white,
                                      ),
                                    ),
                                  ),

                                  // Right: Top Queue / Up Next Button
                                  CupertinoButton(
                                    padding: EdgeInsets.zero,
                                    minSize: 44,
                                    onPressed: () => showQueueSheet(context),
                                    child: inJam
                                        ? const Text(
                                            'Jam',
                                            style: TextStyle(
                                              color: Color(0xFFFF467D),
                                              fontSize: 16,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          )
                                        : const Icon(
                                            CupertinoIcons.text_badge_plus,
                                            semanticLabel: 'Show queue',
                                            size: 22,
                                            color: CupertinoColors.white,
                                          ),
                                  ),
                                ],
                              ),
                            ),

                            if (jamController != null)
                              Column(
                                children: [
                                  JamChatPreview(jam: jamController),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: AppSpacing.sm,
                                    ),
                                    child: JamSleepCountdowns(
                                      jam: jamController,
                                      allowEditing: true,
                                    ),
                                  ),
                                ],
                              )
                            else
                              const SoloSleepCountdown(),

                            // Floating Artwork with Left/Right Swipe Gestures
                            Padding(
                              padding: EdgeInsets.symmetric(
                                vertical: isCompactScreen ? 0 : AppSpacing.sm,
                              ),
                              child: GestureDetector(
                                onHorizontalDragEnd: !sharedControls
                                    ? null
                                    : (details) {
                                        if (details.primaryVelocity != null) {
                                          if (details.primaryVelocity! < -200) {
                                            // Swipe left -> Next track
                                            ref
                                                .read(
                                                  playbackRepositoryProvider,
                                                )
                                                .skipToNext();
                                          } else if (!inJam &&
                                              details.primaryVelocity! > 200) {
                                            // Swipe right -> Previous track
                                            ref
                                                .read(
                                                  playbackRepositoryProvider,
                                                )
                                                .skipToPrevious();
                                          }
                                        }
                                      },
                                child: Hero(
                                  tag: 'current_artwork_${track?.id ?? 'none'}',
                                  child: Container(
                                    transform: emptyJam
                                        ? Matrix4.translationValues(
                                            0,
                                            -artworkSize * .06,
                                            0,
                                          )
                                        : null,
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(22),
                                      boxShadow: [
                                        BoxShadow(
                                          color: CupertinoColors.black
                                              .withOpacity(0.40),
                                          blurRadius: 36,
                                          offset: const Offset(0, 18),
                                        ),
                                      ],
                                    ),
                                    child: emptyJam
                                        ? _EmptyJamArtwork(size: artworkSize)
                                        : AlbumArtwork(
                                            artworkPath: track?.artworkPath,
                                            artworkUrl: track?.artworkUrl,
                                            title: track?.title,
                                            artist: track?.artistName,
                                            size: artworkSize,
                                            borderRadius: 22,
                                          ),
                                  ),
                                ),
                              ),
                            ),
                            Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                // Track Metadata Row: Left-aligned Text + Circular More Button on Right
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: AppSpacing.xl,
                                  ),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.center,
                                    children: [
                                      // Left Text Block
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            TrackTitle(
                                              track: track,
                                              title: track == null
                                                  ? 'No Track Playing'
                                                  : null,
                                              cachedColor: const Color(
                                                0xFFBABABA,
                                              ),
                                              style: const TextStyle(
                                                fontSize: 22,
                                                fontWeight: FontWeight.w700,
                                                letterSpacing: -0.4,
                                                color: CupertinoColors.white,
                                              ),
                                            ),
                                            const SizedBox(height: 3),
                                            Text(
                                              track?.artistName ??
                                                  'Unknown Artist',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontSize: 16,
                                                fontWeight: FontWeight.w400,
                                                color: CupertinoColors.white
                                                    .withOpacity(0.85),
                                              ),
                                            ),
                                            if (track?.displayAlbumName
                                                case final album?) ...[
                                              const SizedBox(height: 2),
                                              Text(
                                                album,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  fontSize: 14,
                                                  fontWeight: FontWeight.w400,
                                                  color: CupertinoColors.white
                                                      .withOpacity(0.55),
                                                ),
                                              ),
                                            ],
                                            if (track != null) ...[
                                              const SizedBox(height: 8),
                                              Wrap(
                                                crossAxisAlignment:
                                                    WrapCrossAlignment.center,
                                                spacing: 8,
                                                runSpacing: 4,
                                                children: [
                                                  TechnicalBadge(
                                                    track: track,
                                                    isDarkBackground: true,
                                                    onTap: () =>
                                                        showAudioInfoSheet(
                                                          context,
                                                          track,
                                                        ),
                                                  ),
                                                  if (lastScrobbledTrack?.id ==
                                                      track.id)
                                                    Container(
                                                      padding:
                                                          const EdgeInsets.symmetric(
                                                            horizontal: 8,
                                                            vertical: 3,
                                                          ),
                                                      decoration: BoxDecoration(
                                                        color: CupertinoColors
                                                            .activeGreen
                                                            .withOpacity(0.2),
                                                        borderRadius:
                                                            BorderRadius.circular(
                                                              999,
                                                            ),
                                                        border: Border.all(
                                                          color: CupertinoColors
                                                              .activeGreen
                                                              .withOpacity(0.5),
                                                          width: 0.5,
                                                        ),
                                                      ),
                                                      child: const Row(
                                                        mainAxisSize:
                                                            MainAxisSize.min,
                                                        children: [
                                                          Icon(
                                                            CupertinoIcons
                                                                .checkmark_alt,
                                                            size: 11,
                                                            color:
                                                                CupertinoColors
                                                                    .activeGreen,
                                                          ),
                                                          SizedBox(width: 4),
                                                          Text(
                                                            'Scrobbled',
                                                            style: TextStyle(
                                                              fontSize: 11,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w600,
                                                              color: CupertinoColors
                                                                  .activeGreen,
                                                            ),
                                                          ),
                                                        ],
                                                      ),
                                                    ),
                                                ],
                                              ),
                                            ],
                                          ],
                                        ),
                                      ),

                                      const SizedBox(width: AppSpacing.md),

                                      // Visible More Button (...)
                                      CupertinoButton(
                                        padding: EdgeInsets.zero,
                                        minSize: 0,
                                        onPressed: () {
                                          if (track != null) {
                                            showTrackActionSheet(
                                              context: context,
                                              track: track,
                                              ref: ref,
                                              trackContext:
                                                  TrackActionContext.nowPlaying,
                                            );
                                          }
                                        },
                                        child: Container(
                                          width: 38,
                                          height: 38,
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            color: CupertinoColors.systemGrey
                                                .withOpacity(0.32),
                                          ),
                                          child: const Center(
                                            child: Icon(
                                              CupertinoIcons.ellipsis,
                                              semanticLabel:
                                                  'More track actions',
                                              size: 20,
                                              color: CupertinoColors.white,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),

                                const SizedBox(height: AppSpacing.sm),

                                // Inline Synced Lyrics (between metadata and scrubber)
                                TickerMode(
                                  enabled: isCurrentRoute,
                                  child: NowPlayingInlineLyrics(
                                    track: track,
                                    isCompactScreen: isCompactScreen,
                                  ),
                                ),

                                const SizedBox(height: AppSpacing.sm),

                                // Apple-Style Scrubber (isolated — only scrubber rebuilds on position ticks)
                                TickerMode(
                                  enabled: isCurrentRoute,
                                  child: _NowPlayingScrubber(
                                    key: ValueKey(track?.id),
                                  ),
                                ),

                                const SizedBox(height: AppSpacing.md),

                                if (playbackMessage != null)
                                  Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                      AppSpacing.xl,
                                      0,
                                      AppSpacing.xl,
                                      AppSpacing.sm,
                                    ),
                                    child: Semantics(
                                      liveRegion: true,
                                      child: Text(
                                        playbackMessage,
                                        textAlign: TextAlign.center,
                                        style: const TextStyle(
                                          color: CupertinoColors.white,
                                          fontSize: 13,
                                        ),
                                      ),
                                    ),
                                  ),

                                // Primary Playback Controls Row (Shuffle, Prev, Play/Pause, Next, Repeat)
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: AppSpacing.xl,
                                  ),
                                  child: Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceEvenly,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.center,
                                    children: [
                                      // Shuffle
                                      CupertinoButton(
                                        padding: EdgeInsets.zero,
                                        onPressed: canChangePlaybackModes
                                            ? () => ref
                                                  .read(
                                                    playbackRepositoryProvider,
                                                  )
                                                  .toggleShuffle()
                                            : null,
                                        child: Icon(
                                          CupertinoIcons.shuffle,
                                          semanticLabel: shuffleMode
                                              ? 'Shuffle on'
                                              : 'Shuffle off',
                                          size: 22,
                                          color: shuffleMode
                                              ? CupertinoColors.systemPink
                                              : CupertinoColors.white
                                                    .withOpacity(0.70),
                                        ),
                                      ),

                                      // Previous
                                      CupertinoButton(
                                        padding: EdgeInsets.zero,
                                        onPressed: inJam
                                            ? null
                                            : () => ref
                                                  .read(
                                                    playbackRepositoryProvider,
                                                  )
                                                  .skipToPrevious(),
                                        child: const Icon(
                                          CupertinoIcons.backward_end_fill,
                                          semanticLabel: 'Previous track',
                                          size: 34,
                                          color: CupertinoColors.white,
                                        ),
                                      ),

                                      // Play/Pause (Large Circular Translucent Button)
                                      CupertinoButton(
                                        padding: EdgeInsets.zero,
                                        onPressed:
                                            playPending || !canTogglePlayback
                                            ? null
                                            : () {
                                                if (locallySuspended) {
                                                  ref
                                                      .read(
                                                        jamControllerProvider,
                                                      )
                                                      ?.resumeLocally();
                                                } else if (isPlaying ||
                                                    isLoadingTrack) {
                                                  ref
                                                      .read(
                                                        playbackRepositoryProvider,
                                                      )
                                                      .pause();
                                                } else if (inJam ||
                                                    track != null) {
                                                  ref
                                                      .read(
                                                        playbackRepositoryProvider,
                                                      )
                                                      .resume();
                                                }
                                              },
                                        child: Container(
                                          width: 74,
                                          height: 74,
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            color: CupertinoColors.white
                                                .withOpacity(0.24),
                                          ),
                                          child: Center(
                                            child: Semantics(
                                              label: playPending
                                                  ? 'Starting Jam playback'
                                                  : isLoadingTrack
                                                  ? 'Cancel loading'
                                                  : isPlaying
                                                  ? 'Pause'
                                                  : 'Play',
                                              child: playPending
                                                  ? const CupertinoActivityIndicator(
                                                      color:
                                                          CupertinoColors.white,
                                                    )
                                                  : isLoadingTrack
                                                  ? const Icon(
                                                      CupertinoIcons.stop_fill,
                                                      size: 28,
                                                      color:
                                                          CupertinoColors.white,
                                                    )
                                                  : isBuffering
                                                  ? const CupertinoActivityIndicator(
                                                      color:
                                                          CupertinoColors.white,
                                                    )
                                                  : Icon(
                                                      isPlaying
                                                          ? CupertinoIcons
                                                                .pause_fill
                                                          : CupertinoIcons
                                                                .play_fill,
                                                      size: 36,
                                                      color:
                                                          CupertinoColors.white,
                                                    ),
                                            ),
                                          ),
                                        ),
                                      ),

                                      // Next
                                      CupertinoButton(
                                        padding: EdgeInsets.zero,
                                        onPressed:
                                            !sharedControls ||
                                                nextPending ||
                                                (inJam &&
                                                    feedback?.canAdvance !=
                                                        true)
                                            ? null
                                            : () => ref
                                                  .read(
                                                    playbackRepositoryProvider,
                                                  )
                                                  .skipToNext(),
                                        child: nextPending
                                            ? Semantics(
                                                label: 'Skipping to next song',
                                                child:
                                                    const CupertinoActivityIndicator(
                                                      color:
                                                          CupertinoColors.white,
                                                    ),
                                              )
                                            : const Icon(
                                                CupertinoIcons.forward_end_fill,
                                                semanticLabel: 'Next track',
                                                size: 34,
                                                color: CupertinoColors.white,
                                              ),
                                      ),

                                      // Repeat
                                      CupertinoButton(
                                        padding: EdgeInsets.zero,
                                        onPressed: canChangePlaybackModes
                                            ? () => ref
                                                  .read(
                                                    playbackRepositoryProvider,
                                                  )
                                                  .cycleRepeatMode()
                                            : null,
                                        child: Icon(
                                          repeatMode == AudioRepeatMode.one
                                              ? CupertinoIcons.repeat_1
                                              : CupertinoIcons.repeat,
                                          semanticLabel: switch (repeatMode) {
                                            AudioRepeatMode.off => 'Repeat off',
                                            AudioRepeatMode.all => 'Repeat all',
                                            AudioRepeatMode.one => 'Repeat one',
                                          },
                                          size: 22,
                                          color:
                                              repeatMode != AudioRepeatMode.off
                                              ? CupertinoColors.systemPink
                                              : CupertinoColors.white
                                                    .withOpacity(0.70),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),

                                const SizedBox(height: AppSpacing.xl),

                                // Bottom secondary controls.
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: AppSpacing.xxl,
                                  ),
                                  child: Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceEvenly,
                                    children: [
                                      // Favorite
                                      CupertinoButton(
                                        padding: EdgeInsets.zero,
                                        onPressed: track == null
                                            ? null
                                            : () async {
                                                final result = await ref
                                                    .read(
                                                      favoriteRepositoryProvider,
                                                    )
                                                    .toggleFavorite(track.id);
                                                final failure =
                                                    result.failureOrNull;
                                                if (failure == null ||
                                                    !context.mounted) {
                                                  return;
                                                }
                                                await showCupertinoDialog<void>(
                                                  context: context,
                                                  builder: (context) =>
                                                      CupertinoAlertDialog(
                                                        title: const Text(
                                                          'Couldn’t Update Like',
                                                        ),
                                                        content: Text(
                                                          failure.message,
                                                        ),
                                                        actions: [
                                                          CupertinoDialogAction(
                                                            onPressed: () =>
                                                                Navigator.pop(
                                                                  context,
                                                                ),
                                                            child: const Text(
                                                              'OK',
                                                            ),
                                                          ),
                                                        ],
                                                      ),
                                                );
                                              },
                                        child: Container(
                                          width: 48,
                                          height: 48,
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            color: CupertinoColors.white
                                                .withOpacity(0.08),
                                            border: Border.all(
                                              color: CupertinoColors.white
                                                  .withOpacity(0.25),
                                              width: 1.0,
                                            ),
                                          ),
                                          child: Icon(
                                            isFav
                                                ? CupertinoIcons.heart_fill
                                                : CupertinoIcons.heart,
                                            semanticLabel: isFav
                                                ? 'Remove from favorites'
                                                : 'Add to favorites',
                                            size: 24,
                                            color: isFav
                                                ? CupertinoColors.systemPink
                                                : CupertinoColors.white,
                                          ),
                                        ),
                                      ),

                                      // Lyrics
                                      CupertinoButton(
                                        padding: EdgeInsets.zero,
                                        onPressed: () {
                                          if (track != null) {
                                            showLyricsSheet(
                                              context,
                                              track,
                                              followPlayback: true,
                                            );
                                          }
                                        },
                                        child: Container(
                                          width: 48,
                                          height: 48,
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            color: CupertinoColors.white
                                                .withOpacity(0.08),
                                            border: Border.all(
                                              color: CupertinoColors.white
                                                  .withOpacity(0.25),
                                              width: 1.0,
                                            ),
                                          ),
                                          child: const Icon(
                                            CupertinoIcons.quote_bubble,
                                            semanticLabel: 'Show lyrics',
                                            size: 22,
                                            color: CupertinoColors.white,
                                          ),
                                        ),
                                      ),

                                      SleepTimerButton(jam: jamController),

                                      // Queue
                                      CupertinoButton(
                                        padding: EdgeInsets.zero,
                                        onPressed: () =>
                                            showQueueSheet(context),
                                        child: Container(
                                          width: 48,
                                          height: 48,
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            color: CupertinoColors.white
                                                .withOpacity(0.08),
                                            border: Border.all(
                                              color: CupertinoColors.white
                                                  .withOpacity(0.25),
                                              width: 1.0,
                                            ),
                                          ),
                                          child: const Icon(
                                            CupertinoIcons.text_badge_plus,
                                            semanticLabel: 'Show queue',
                                            size: 22,
                                            color: CupertinoColors.white,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),

                            // Home Indicator Bar
                            Center(
                              child: Container(
                                margin: const EdgeInsets.only(bottom: 6),
                                width: 135,
                                height: 5,
                                decoration: BoxDecoration(
                                  color: CupertinoColors.white.withOpacity(
                                    0.35,
                                  ),
                                  borderRadius: BorderRadius.circular(2.5),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyJamBackdrop extends StatelessWidget {
  const _EmptyJamBackdrop();

  @override
  Widget build(BuildContext context) {
    return const DecoratedBox(
      decoration: BoxDecoration(
        gradient: RadialGradient(
          center: Alignment(.4, -.59),
          radius: .56,
          colors: [Color(0xFF2E1C0D), Color(0xFF0C0709)],
        ),
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(-.62, -.66),
            radius: .45,
            colors: [Color(0xC932171C), Color(0x0032171C)],
          ),
        ),
      ),
    );
  }
}

class _EmptyJamArtwork extends StatelessWidget {
  const _EmptyJamArtwork({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: const BorderRadius.all(Radius.circular(22)),
        border: Border.all(color: const Color(0x33CB8944)),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment(1, -.3),
          colors: [Color(0xFF943F29), Color(0xFF8A531E), Color(0xFF4E320D)],
          stops: [0, .57, 1],
        ),
      ),
    );
  }
}

/// Isolated scrubber widget that watches the high-frequency position stream.
/// Uses AnimationController to lerp smoothly between ~200ms position ticks
/// for a premium 60fps scrubber feel.
class _NowPlayingScrubber extends ConsumerStatefulWidget {
  const _NowPlayingScrubber({super.key});

  @override
  ConsumerState<_NowPlayingScrubber> createState() =>
      _NowPlayingScrubberState();
}

class _NowPlayingScrubberState extends ConsumerState<_NowPlayingScrubber>
    with SingleTickerProviderStateMixin {
  static const _seekToleranceMs = 200;
  static const _seekTimeout = Duration(seconds: 2);

  bool _isScrubbing = false;
  double _scrubValue = 0.0;
  double? _pendingSeekMs;
  double? _lastPositionMs;
  Timer? _seekTimer;
  int _seekRequest = 0;

  late final AnimationController _lerpController;
  double _lerpStart = 0.0;
  double _lerpEnd = 0.0;

  @override
  void initState() {
    super.initState();
    _lerpController =
        AnimationController(
          vsync: this,
          duration: const Duration(milliseconds: 200),
        )..addListener(() {
          if (!_isScrubbing && mounted) {
            setState(() {});
          }
        });
  }

  @override
  void dispose() {
    _seekTimer?.cancel();
    _lerpController.dispose();
    super.dispose();
  }

  double get _interpolatedPosition =>
      _lerpStart + (_lerpEnd - _lerpStart) * _lerpController.value;

  void _snapTo(double positionMs) {
    _lerpController.stop();
    _lerpStart = positionMs;
    _lerpEnd = positionMs;
  }

  void _updatePosition(double positionMs, {required bool isPlaying}) {
    final previousMs = _lastPositionMs;
    if (positionMs == previousMs) return;
    _lastPositionMs = positionMs;

    final pendingSeekMs = _pendingSeekMs;
    if (pendingSeekMs != null) {
      if ((positionMs - pendingSeekMs).abs() <= _seekToleranceMs) {
        _seekTimer?.cancel();
        _pendingSeekMs = null;
        _snapTo(positionMs);
      }
      return;
    }

    if (_isScrubbing ||
        !isPlaying ||
        previousMs == null ||
        positionMs < previousMs ||
        positionMs - previousMs > 1000) {
      _snapTo(positionMs);
    } else {
      _lerpStart = _interpolatedPosition;
      _lerpEnd = positionMs;
      _lerpController.forward(from: 0.0);
    }
  }

  void _startScrubbing(double value) {
    _seekRequest++;
    _seekTimer?.cancel();
    setState(() {
      _pendingSeekMs = null;
      _isScrubbing = true;
      _scrubValue = value;
    });
  }

  Future<void> _seek(double value) async {
    final request = ++_seekRequest;
    _seekTimer?.cancel();
    setState(() {
      _isScrubbing = false;
      _pendingSeekMs = value;
      _snapTo(value);
    });
    _seekTimer = Timer(_seekTimeout, () => _restorePosition(request));
    try {
      await ref
          .read(playbackRepositoryProvider)
          .seek(Duration(milliseconds: value.round()));
    } catch (error, stackTrace) {
      AppLogger.warning(
        LogCategory.playback,
        'Now Playing seek failed',
        error,
        stackTrace,
      );
      _restorePosition(request);
    }
  }

  void _restorePosition(int request) {
    if (!mounted || request != _seekRequest || _pendingSeekMs == null) return;
    _seekTimer?.cancel();
    setState(() {
      _pendingSeekMs = null;
      _snapTo(ref.read(playbackPositionProvider).inMilliseconds.toDouble());
    });
  }

  String _formatDuration(Duration d) {
    final minutes = d.inMinutes;
    final seconds = d.inSeconds % 60;
    return '$minutes:${seconds.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final duration = ref.watch(
      playerStateProvider.select((s) => s.value?.duration ?? Duration.zero),
    );
    final rawPosition = ref.watch(playbackPositionProvider);

    final isPlaying = ref.watch(
      playerStateProvider.select((s) => s.value?.isPlaying ?? false),
    );
    _updatePosition(
      rawPosition.inMilliseconds.toDouble(),
      isPlaying: isPlaying,
    );

    final hasDuration = duration.inMilliseconds > 0;
    final maxMs = hasDuration ? duration.inMilliseconds.toDouble() : 1.0;
    if (!hasDuration && (_isScrubbing || _pendingSeekMs != null)) {
      _seekTimer?.cancel();
      _isScrubbing = false;
      _pendingSeekMs = null;
      _snapTo(rawPosition.inMilliseconds.toDouble());
    }
    final curMs =
        (_isScrubbing ? _scrubValue : _pendingSeekMs ?? _interpolatedPosition)
            .clamp(0.0, maxMs);

    final remainingMs = (maxMs - curMs).toInt().clamp(0, 86400000);
    final remainingDuration = Duration(milliseconds: remainingMs);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
      child: Column(
        children: [
          Material(
            type: MaterialType.transparency,
            child: SliderTheme(
              data: SliderThemeData(
                trackHeight: 4.0,
                activeTrackColor: CupertinoColors.white,
                inactiveTrackColor: CupertinoColors.white.withOpacity(0.3),
                thumbColor: CupertinoColors.white,
                overlayColor: CupertinoColors.white.withOpacity(0.1),
                thumbShape: const RoundSliderThumbShape(
                  enabledThumbRadius: 6.0,
                ),
                overlayShape: const RoundSliderOverlayShape(
                  overlayRadius: 14.0,
                ),
                trackShape: const RoundedRectSliderTrackShape(),
              ),
              child: Slider(
                value: hasDuration ? curMs : 0.0,
                min: 0.0,
                max: maxMs,
                onChangeStart: hasDuration ? _startScrubbing : null,
                onChanged: hasDuration
                    ? (value) => setState(() => _scrubValue = value)
                    : null,
                onChangeEnd: hasDuration
                    ? (value) => unawaited(_seek(value))
                    : null,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4.0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  _formatDuration(
                    hasDuration
                        ? Duration(milliseconds: curMs.toInt())
                        : rawPosition,
                  ),
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: CupertinoColors.white.withOpacity(0.65),
                  ),
                ),
                Text(
                  hasDuration ? '-${_formatDuration(remainingDuration)}' : '—',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: CupertinoColors.white.withOpacity(0.65),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
