import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/bootstrap/providers.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/widgets/cupertino_modal_sheet.dart';
import '../../../jam/presentation/jam_providers.dart';
import '../../../jam/presentation/jam_moment_sheet.dart';
import '../../../jam/domain/jam_moment.dart';
import '../../../library/domain/entities/music_entities.dart';
import '../../../library/presentation/widgets/album_artwork.dart';
import '../../data/online_lyrics_client.dart';
import '../../domain/entities/lyric_model.dart';
import '../widgets/lyric_line_widget.dart';
import '../widgets/lyrics_artwork_backdrop.dart';
import '../widgets/lyrics_source_picker.dart';
import '../../../cache/presentation/track_title.dart';

void showLyricsSheet(
  BuildContext context,
  Track track, {
  bool followPlayback = false,
  int? initialPosition,
  bool readOnly = false,
}) {
  final showSheet = followPlayback
      ? showCupertinoModalSheet
      : showCupertinoModalPopup<void>;
  showSheet(
    context: context,
    builder: (context) => Consumer(
      builder: (context, ref, child) {
        final displayedTrack = followPlayback
            ? ref
                      .watch(
                        playerStateProvider.select((s) {
                          final current = s.value?.currentTrack;
                          return (
                            track: current,
                            revision: identityHashCode(current),
                          );
                        }),
                      )
                      .track ??
                  track
            : track;
        return LyricsSheet(
          key: ValueKey(displayedTrack.id),
          track: displayedTrack,
          initialPosition: initialPosition,
          readOnly: readOnly,
        );
      },
    ),
  );
}

class LyricsSheet extends ConsumerStatefulWidget {
  final Track track;

  const LyricsSheet({
    super.key,
    required this.track,
    this.initialPosition,
    this.readOnly = false,
  });

  final int? initialPosition;
  final bool readOnly;

  @override
  ConsumerState<LyricsSheet> createState() => _LyricsSheetState();
}

class _LyricsSheetState extends ConsumerState<LyricsSheet> {
  static const _followDuration = Duration(milliseconds: 300);
  static const _followAnchor = 0.45;
  static const _thumbnailSize = 48.0;
  static const _secondaryText = Color(0xffd8cbe3);
  final _scrollController = ScrollController(keepScrollOffset: false);
  final _dragDistance = ValueNotifier(0.0);
  final GlobalKey _viewportKey = GlobalKey();
  final Map<int, GlobalKey> _lineKeys = {};

  bool _userScrolledManually = false;
  int _activeIndex = -1;
  int _anchorIndex = 0;
  List<LyricLine>? _positionedLines;
  bool _alignmentScheduled = false;
  bool _animateAlignment = false;
  LyricSource? _previewSource;
  LyricsRequest? _request;
  late bool _locatingSharedLine = widget.initialPosition != null;
  late bool _showingSharedLine = widget.initialPosition != null;

  @override
  void dispose() {
    _scrollController.dispose();
    _dragDistance.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(LyricsSheet oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.track.id != widget.track.id) _previewSource = null;
  }

  void _resetPosition() {
    _activeIndex = -1;
    _positionedLines = null;
    _userScrolledManually = false;
    _lineKeys.clear();
    _anchorIndex = 0;
  }

  GlobalKey _getKeyForIndex(int index) {
    return _lineKeys.putIfAbsent(index, () => GlobalKey());
  }

  void _scheduleAlignment({bool animate = true}) {
    _animateAlignment = animate;
    if (_alignmentScheduled) return;
    _alignmentScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _alignmentScheduled = false;
      if (mounted) _alignActiveLine(animate: _animateAlignment);
    });
  }

  void _alignActiveLine({required bool animate}) {
    final index = _activeIndex;
    if ((_userScrolledManually && !_locatingSharedLine) ||
        !_scrollController.hasClients ||
        index < 0) {
      return;
    }

    final row = _lineKeys[index]?.currentContext?.findRenderObject();
    final viewport = _viewportKey.currentContext?.findRenderObject();
    if (row is! RenderBox || !row.hasSize) {
      if (index == _anchorIndex) return;
      // Anchor the viewport on the requested row so its height is laid out
      // even when preceding rows have variable height.
      _scrollController.jumpTo(0);
      setState(() {
        _anchorIndex = index;
        _lineKeys.clear();
      });
      _scheduleAlignment(animate: false);
      return;
    }
    if (viewport is! RenderBox || !viewport.hasSize) return;

    final position = _scrollController.position;
    final rowTop = row.localToGlobal(Offset.zero, ancestor: viewport).dy;
    final target =
        (position.pixels +
                rowTop +
                row.size.height / 2 -
                viewport.size.height * _followAnchor)
            .clamp(position.minScrollExtent, position.maxScrollExtent);
    if (_showingSharedLine) _locatingSharedLine = false;
    if ((position.pixels - target).abs() < 0.5) return;
    if (animate && !MediaQuery.disableAnimationsOf(context)) {
      unawaited(
        _scrollController.animateTo(
          target,
          duration: _followDuration,
          curve: Curves.easeOutCubic,
        ),
      );
    } else {
      _scrollController.jumpTo(target);
    }
  }

  void _seekToLine(int index, LyricLine line) {
    if (widget.readOnly) return;
    final jam = ref.read(jamControllerProvider);
    if (jam?.joined == true && jam?.controlsPlayback != true) return;
    if (ref.read(playerStateProvider).value?.currentTrack?.id !=
        widget.track.id) {
      return;
    }
    unawaited(
      ref
          .read(playbackRepositoryProvider)
          .seek(Duration(milliseconds: line.timestampMs)),
    );
    if (jam?.joined == true && !_showingSharedLine) return;
    _showingSharedLine = false;
    setState(() {
      _userScrolledManually = false;
      _activeIndex = index;
    });
    _scheduleAlignment();
  }

  Widget _shareableLine(
    TrackLyrics lyrics,
    int index,
    String text,
    Widget child,
  ) {
    final jam = ref.read(jamControllerProvider);
    if (widget.readOnly ||
        jam == null ||
        !jam.chat.supportsMoments ||
        widget.track.youtubeVideoId == null ||
        !jamCanShareLyrics(lyrics.source) ||
        text.trim().isEmpty) {
      return child;
    }
    Future<void> menu() async {
      if (!jam.chat.canShareMoment) return;
      final track = widget.track;
      final multiple = await showCupertinoModalPopup<bool>(
        context: context,
        builder: (context) => CupertinoActionSheet(
          actions: [
            CupertinoActionSheetAction(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Share This Line'),
            ),
            CupertinoActionSheetAction(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Select Multiple Lines'),
            ),
          ],
          cancelButton: CupertinoActionSheetAction(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
        ),
      );
      if (multiple == null || !mounted) return;
      await showJamMomentComposer(
        context,
        jam,
        track: track,
        lyrics: lyrics,
        line: index,
        selectMultiple: multiple,
      );
    }

    return Semantics(
      customSemanticsActions: {
        const CustomSemanticsAction(label: 'Share lyrics'): menu,
      },
      child: GestureDetector(
        onLongPress: menu,
        behavior: HitTestBehavior.opaque,
        child: child,
      ),
    );
  }

  Widget _buildTimedLyrics(TrackLyrics lyrics, {required bool isCurrentTrack}) {
    final jam = ref.watch(jamControlsProvider).value;
    final lines = lyrics.lines;
    final canSeek =
        !widget.readOnly &&
        isCurrentTrack &&
        (jam?.joined != true || jam!.transport);
    final anchor = _anchorIndex.clamp(0, lines.length - 1);
    final centerKey = ValueKey(('lyrics-after', anchor));
    const horizontalPadding = EdgeInsets.symmetric(horizontal: AppSpacing.xl);

    Widget row(int index) {
      final line = lines[index];
      return _shareableLine(
        lyrics,
        index,
        line.text,
        LyricLineWidget(
          key: _getKeyForIndex(index),
          line: line.text.isEmpty
              ? LyricLine(
                  timestampMs: line.timestampMs,
                  text: '♪',
                  sequence: line.sequence,
                )
              : line,
          isActive: index == _activeIndex,
          isDark: true,
          enableScale: false,
          enableSimulatedLineSweep: false,
          padding: const EdgeInsets.symmetric(vertical: 8),
          activeStyle: const TextStyle(
            fontSize: 26,
            fontWeight: FontWeight.w800,
            height: 1.22,
            color: CupertinoColors.white,
          ),
          inactiveStyle: const TextStyle(
            fontSize: 19,
            fontWeight: FontWeight.w500,
            height: 1.28,
            color: _secondaryText,
          ),
          nextLineTimestampMs: index + 1 < lines.length
              ? lines[index + 1].timestampMs
              : null,
          onTap: canSeek ? () => _seekToLine(index, line) : null,
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) =>
          NotificationListener<ScrollNotification>(
            onNotification: (notification) {
              if (notification is UserScrollNotification &&
                  notification.direction != ScrollDirection.idle &&
                  !_userScrolledManually) {
                setState(() => _userScrolledManually = true);
              }
              return false;
            },
            child: CustomScrollView(
              key: _viewportKey,
              controller: _scrollController,
              center: centerKey,
              anchor: anchor == 0 ? 0 : _followAnchor,
              physics: const BouncingScrollPhysics(
                parent: AlwaysScrollableScrollPhysics(),
              ),
              semanticChildCount: lines.length,
              slivers: [
                SliverPadding(
                  key: ValueKey(('lyrics-before', anchor)),
                  padding: horizontalPadding,
                  sliver: SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (context, index) => row(anchor - 1 - index),
                      childCount: anchor,
                      semanticIndexCallback: (widget, index) =>
                          anchor - 1 - index,
                    ),
                  ),
                ),
                SliverPadding(
                  key: centerKey,
                  padding: horizontalPadding,
                  sliver: SliverList.builder(
                    itemCount: lines.length - anchor,
                    semanticIndexOffset: anchor,
                    itemBuilder: (context, index) => row(anchor + index),
                  ),
                ),
                SliverToBoxAdapter(
                  child: SizedBox(
                    height: constraints.maxHeight * (1 - _followAnchor),
                  ),
                ),
              ],
            ),
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final track = widget.track;
    final lookup = lyricsTrack(track);
    final playbackItem = ref.watch(lyricsPlaybackItemProvider);
    final isCurrentTrack = playbackItem.trackId == track.id;
    final selection = isCurrentTrack
        ? ref.watch(lyricsSourceSelectionProvider)
        : _previewSource;
    final stored = ref.watch(trackLyricsProvider(track.id)).value;
    final sources = {
      ...ref.watch(availableOnlineLyricsSourcesProvider(lookup)),
      if (stored?.hasLyrics == true && stored!.source != LyricSource.none)
        stored.source,
    }.toList();
    final request = (track: lookup, source: selection);
    if (request != _request) {
      _request = request;
      _resetPosition();
    }
    final result = ref.watch(resolvedLyricsProvider(request));
    final lyrics = result.isLoading ? null : result.value;
    if (!isCurrentTrack && !_showingSharedLine) {
      _activeIndex = -1;
      _positionedLines = null;
    }

    ref.listen<Duration>(playbackPositionProvider, (prev, next) {
      if (_showingSharedLine ||
          ref.read(playerStateProvider).value?.currentTrack?.id != track.id ||
          lyrics?.isSynchronized != true) {
        return;
      }
      final newIndex = lyrics!.findActiveIndex(next);
      final previousIndex = _activeIndex;
      if (newIndex != previousIndex) {
        setState(() => _activeIndex = newIndex);
        if (!_userScrolledManually && newIndex >= 0) {
          final isAdjacentPlayback =
              previousIndex >= 0 &&
              newIndex == previousIndex + 1 &&
              (lyrics.lines[newIndex].timestampMs -
                      lyrics.lines[previousIndex].timestampMs) >=
                  _followDuration.inMilliseconds;
          _scheduleAlignment(animate: isAdjacentPlayback);
        }
      }
    });

    if ((isCurrentTrack || _showingSharedLine) &&
        lyrics?.isSynchronized == true &&
        !identical(_positionedLines, lyrics!.lines)) {
      _positionedLines = lyrics.lines;
      final initial = widget.initialPosition;
      _activeIndex = lyrics.findActiveIndex(
        _showingSharedLine && initial != null
            ? Duration(milliseconds: initial)
            : ref.read(playbackPositionProvider),
      );
      if (_showingSharedLine && _activeIndex >= 0) {
        _anchorIndex = _activeIndex;
        _locatingSharedLine = true;
        _userScrolledManually = true;
        _scheduleAlignment(animate: false);
      }
      if (!_userScrolledManually && _activeIndex >= 0) {
        _scheduleAlignment(animate: false);
      }
    }

    final size = MediaQuery.sizeOf(context);
    final topInset = MediaQuery.paddingOf(context).top;
    final sheetHeight = (size.height * 0.91).clamp(0.0, size.height - topInset);
    final sheet = SizedBox(
      height: sheetHeight,
      width: double.infinity,
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        child: Stack(
          fit: StackFit.expand,
          children: [
            LyricsArtworkBackdrop(track: track, thumbnailSize: _thumbnailSize),
            SafeArea(
              top: false,
              minimum: const EdgeInsets.only(bottom: 8),
              child: Column(
                children: [
                  _grabber(),
                  _header(
                    track,
                    LyricsSourcePicker(
                      key: ValueKey((
                        track.id,
                        playbackItem.itemId,
                        isCurrentTrack,
                      )),
                      selected: selection,
                      sources: sources,
                      onSelected: (source) {
                        if (source == selection) return;
                        if (isCurrentTrack) {
                          if (ref.read(lyricsPlaybackItemProvider) !=
                              playbackItem) {
                            return;
                          }
                          ref
                              .read(lyricsSourceSelectionProvider.notifier)
                              .select(source);
                        } else {
                          setState(() => _previewSource = source);
                        }
                      },
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Expanded(
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        KeyedSubtree(
                          key: ValueKey(request),
                          child: _body(
                            result,
                            lyrics,
                            request: request,
                            isCurrentTrack: isCurrentTrack,
                          ),
                        ),
                        if (isCurrentTrack &&
                            _userScrolledManually &&
                            lyrics?.isSynchronized == true)
                          PositionedDirectional(
                            bottom: 8,
                            end: AppSpacing.lg,
                            child: _returnToLine(),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    return ValueListenableBuilder<double>(
      valueListenable: _dragDistance,
      child: sheet,
      builder: (context, offset, child) =>
          Transform.translate(offset: Offset(0, offset), child: child),
    );
  }

  Widget _grabber() => GestureDetector(
    key: const ValueKey('lyrics-drag-handle'),
    behavior: HitTestBehavior.opaque,
    onVerticalDragUpdate: (details) {
      _dragDistance.value = (_dragDistance.value + details.delta.dy).clamp(
        0,
        double.infinity,
      );
    },
    onVerticalDragCancel: () => _dragDistance.value = 0,
    onVerticalDragEnd: (details) {
      if ((_dragDistance.value >= 96 || (details.primaryVelocity ?? 0) > 350) &&
          ModalRoute.of(context)?.isCurrent == true &&
          Navigator.of(context).canPop()) {
        Navigator.of(context).pop();
      } else {
        _dragDistance.value = 0;
      }
    },
    child: SizedBox(
      width: double.infinity,
      height: 28,
      child: Center(
        child: Container(
          width: 37,
          height: 5,
          decoration: BoxDecoration(
            color: const Color(0x80ded6ea),
            borderRadius: BorderRadius.circular(3),
          ),
        ),
      ),
    ),
  );

  Widget _header(Track track, Widget sourcePicker) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
    child: Column(
      children: [
        Row(
          children: [
            Expanded(
              child: Semantics(
                header: true,
                child: const Text(
                  'Lyrics',
                  style: TextStyle(
                    color: CupertinoColors.white,
                    fontSize: 29,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.7,
                  ),
                ),
              ),
            ),
            CupertinoButton(
              onPressed: () => Navigator.of(context).pop(),
              minimumSize: const Size(44, 44),
              padding: EdgeInsets.zero,
              child: const LyricsGlass(
                radius: 24,
                child: SizedBox.square(
                  dimension: 44,
                  child: Icon(
                    CupertinoIcons.xmark,
                    semanticLabel: 'Close lyrics',
                    color: CupertinoColors.white,
                    size: 18,
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        LayoutBuilder(
          builder: (context, constraints) {
            final metadata = Row(
              children: [
                AlbumArtwork(
                  key: ValueKey((track.artworkPath, track.artworkUrl)),
                  artworkPath: track.artworkPath,
                  artworkUrl: track.artworkUrl,
                  title: track.title,
                  artist: track.artistName,
                  borderRadius: 9,
                  size: _thumbnailSize,
                  showPlaceholderWhileLoading: true,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TrackTitle(
                        track: track,
                        maxLines: 2,
                        cachedColor: _secondaryText,
                        style: const TextStyle(
                          color: CupertinoColors.white,
                          fontWeight: FontWeight.w600,
                          fontSize: 17,
                        ),
                      ),
                      if (track.artistName case final String artist
                          when artist.isNotEmpty)
                        Text(
                          artist,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: _secondaryText,
                            fontSize: 15,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            );
            if (constraints.maxWidth < 285 ||
                MediaQuery.textScalerOf(context).scale(16) > 23) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [metadata, const SizedBox(height: 4), sourcePicker],
              );
            }
            return Row(
              children: [
                Expanded(child: metadata),
                const SizedBox(width: AppSpacing.sm),
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: constraints.maxWidth * 0.48,
                  ),
                  child: sourcePicker,
                ),
              ],
            );
          },
        ),
      ],
    ),
  );

  Widget _body(
    AsyncValue<TrackLyrics?> result,
    TrackLyrics? lyrics, {
    required LyricsRequest request,
    required bool isCurrentTrack,
  }) {
    if (result.isLoading) {
      return Align(
        alignment: Alignment.topCenter,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Semantics(
            label: 'Loading lyrics',
            liveRegion: true,
            child: const CupertinoActivityIndicator(color: _secondaryText),
          ),
        ),
      );
    }
    final source = request.source;
    if (result.hasError) {
      return _status(
        source == null
            ? 'Couldn’t load lyrics.'
            : 'Couldn’t load lyrics from ${lyricsSourceName(source)}.',
        retry: () {
          if (ref.read(trackLyricsProvider(request.track.id)).hasError) {
            ref.invalidate(trackLyricsProvider(request.track.id));
          }
          ref.invalidate(onlineLyricsProvider(request));
        },
      );
    }
    if (lyrics == null || !lyrics.hasLyrics) {
      return _status(
        source == null
            ? "Lyrics aren't available for this song."
            : '${lyricsSourceName(source)} has no lyrics for this song.',
        icon: CupertinoIcons.quote_bubble,
      );
    }
    if (lyrics.isSynchronized && lyrics.lines.isNotEmpty) {
      return _buildTimedLyrics(lyrics, isCurrentTrack: isCurrentTrack);
    }

    final lines = jamMomentLines(lyrics);
    return ListView.builder(
      controller: _scrollController,
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.xl,
        6,
        AppSpacing.xl,
        AppSpacing.lg,
      ),
      itemCount: lines.length,
      itemBuilder: (context, index) {
        final text = lines[index].text;
        return text.isEmpty
            ? const SizedBox(height: AppSpacing.sm)
            : _shareableLine(
                lyrics,
                index,
                text,
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Text(
                    text,
                    style: const TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w500,
                      height: 1.4,
                      color: _secondaryText,
                    ),
                  ),
                ),
              );
      },
    );
  }

  Widget _status(String message, {IconData? icon, VoidCallback? retry}) =>
      SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          children: [
            if (icon != null) ...[
              Icon(icon, color: _secondaryText, size: 27),
              const SizedBox(height: AppSpacing.xs),
            ],
            Semantics(
              liveRegion: true,
              child: Text(
                message,
                textAlign: TextAlign.center,
                style: const TextStyle(color: _secondaryText),
              ),
            ),
            if (retry != null)
              CupertinoButton(
                onPressed: retry,
                child: const Text(
                  'Retry',
                  style: TextStyle(color: Color(0xffdeb5ff)),
                ),
              ),
          ],
        ),
      );

  Widget _returnToLine() => CupertinoButton(
    padding: EdgeInsets.zero,
    onPressed: () {
      setState(() {
        _userScrolledManually = false;
        _showingSharedLine = false;
        if (_positionedLines case final lines?) {
          _activeIndex = TrackLyrics.calculateActiveIndex(
            lines,
            ref.read(playbackPositionProvider),
          );
        }
      });
      if (_activeIndex >= 0) _scheduleAlignment();
    },
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0xff322942),
        borderRadius: BorderRadius.circular(22),
      ),
      child: const Padding(
        padding: EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              CupertinoIcons.arrow_down_to_line,
              size: 16,
              color: CupertinoColors.white,
            ),
            SizedBox(width: 6),
            Text(
              'Current line',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: CupertinoColors.white,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
