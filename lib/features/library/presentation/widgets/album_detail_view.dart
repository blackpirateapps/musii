import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/bootstrap/providers.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/services/url_launcher_service.dart';
import '../../../favorites/domain/album_favorite.dart';
import '../../../jam/presentation/jam_providers.dart';
import '../../../listenbrainz/data/listenbrainz_api.dart';
import '../../../listenbrainz/presentation/listenbrainz_links.dart';
import '../../../listenbrainz/presentation/listenbrainz_providers.dart';
import '../../../playback/presentation/widgets/mini_player.dart';
import '../../../playback/presentation/widgets/collection_queue_button.dart';
import '../../domain/entities/music_entities.dart';
import 'album_artwork.dart';
import 'album_listenbrainz_card.dart';
import 'artwork_backdrop.dart';
import 'track_overflow_sheet.dart';
import '../../../cache/presentation/track_title.dart';
import 'track_selection.dart';

class AlbumDetailView extends ConsumerStatefulWidget {
  const AlbumDetailView({
    super.key,
    required this.album,
    required this.tracks,
    this.onArtist,
    this.saveTracks,
    this.footer,
    this.downloadAction,
    this.libraryAction,
    this.loadTracksForQueue,
    this.canFavorite = true,
  });

  final AlbumFavorite album;
  final List<Track> tracks;
  final VoidCallback? onArtist;
  final Future<void> Function(List<Track>)? saveTracks;
  final Widget? footer;
  final Widget? downloadAction;
  final Widget? libraryAction;
  final Future<List<Track>> Function()? loadTracksForQueue;
  final bool canFavorite;

  @override
  ConsumerState<AlbumDetailView> createState() => _AlbumDetailViewState();
}

class _AlbumDetailViewState extends ConsumerState<AlbumDetailView> {
  bool _savingFavorite = false;
  int _playRequest = 0;

  Future<void> _setFavorite(bool selected) async {
    if (_savingFavorite) return;
    setState(() => _savingFavorite = true);
    final result = await ref
        .read(albumFavoriteRepositoryProvider)
        .setFavorite(widget.album, selected);
    if (!mounted) return;
    setState(() => _savingFavorite = false);
    if (result.failureOrNull case final failure?) {
      await _showError(failure.message);
    }
  }

  Future<void> _play(
    int index, {
    bool shuffle = false,
    bool collection = false,
  }) async {
    final request = ++_playRequest;
    final tracks = widget.tracks;
    final artworkPath = widget.album.artworkPath;
    try {
      await widget.saveTracks?.call(tracks);
      if (!mounted || request != _playRequest) return;
      final effectiveTracks = [
        for (final track in tracks)
          if (artworkPath != null && (track.artworkPath?.isEmpty ?? true))
            track.copyWith(artworkPath: artworkPath)
          else
            track,
      ];
      final playback = ref.read(playbackRepositoryProvider);
      if (!collection && ref.read(jamControllerProvider)?.joined == true) {
        await playback.playTrack(effectiveTracks[index]);
      } else {
        await playback.playCollection(
          effectiveTracks,
          startIndex: index,
          shuffle: shuffle,
        );
      }
    } catch (error) {
      if (mounted && request == _playRequest) {
        await _showError(
          error is AppFailure ? error.message : 'Could not play this album.',
        );
      }
    }
  }

  Future<void> _trackOptions(Track track, int index) async {
    try {
      await widget.saveTracks?.call([track]);
      if (!mounted) return;
      await showTrackActionSheet(
        context: context,
        track: track,
        ref: ref,
        trackContext: TrackActionContext.album,
        onPlay: () => _play(index),
      );
    } catch (error) {
      if (mounted) {
        await _showError(
          error is AppFailure ? error.message : 'Could not open track actions.',
        );
      }
    }
  }

  Future<void> _showError(String message) => showCupertinoDialog<void>(
    context: context,
    builder: (context) => CupertinoAlertDialog(
      content: Text(message),
      actions: [
        CupertinoDialogAction(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('OK'),
        ),
      ],
    ),
  );

  void _showOptions(bool? favorite, ListenBrainzStats? stats) {
    final youtube = widget.album.identity.source == AlbumSource.youtube;
    final count = widget.tracks.length;
    final minutes =
        widget.tracks.fold<int>(0, (sum, track) => sum + track.durationMs) ~/
        60000;
    final summary = [
      if (count > 0) '$count ${count == 1 ? 'song' : 'songs'}',
      if (minutes > 0) '$minutes min',
    ].join(' · ');
    showCupertinoModalPopup<void>(
      context: context,
      builder: (sheetContext) => CupertinoActionSheet(
        title: Text(widget.album.title),
        message: summary.isEmpty ? null : Text(summary),
        actions: [
          CupertinoActionSheetAction(
            onPressed: () {
              Navigator.of(sheetContext).pop();
              openListenBrainzItem(
                context,
                _listenBrainzAlbum,
                mbid: stats?.mbid,
              );
            },
            child: const Text('View on ListenBrainz'),
          ),
          if (favorite != null)
            CupertinoActionSheetAction(
              onPressed: () {
                Navigator.of(sheetContext).pop();
                _setFavorite(!favorite);
              },
              child: Text(_favoriteLabel(favorite)),
            ),
          if (youtube)
            CupertinoActionSheetAction(
              onPressed: () async {
                Navigator.of(sheetContext).pop();
                final opened = await const DefaultUrlLauncherService().launch(
                  Uri.https(
                    'music.youtube.com',
                    '/browse/${widget.album.browseId}',
                  ),
                );
                if (mounted && !opened) {
                  await _showError('Could not open YouTube Music.');
                }
              },
              child: const Text('View on YouTube Music'),
            ),
        ],
        cancelButton: CupertinoActionSheetAction(
          onPressed: () => Navigator.of(sheetContext).pop(),
          child: const Text('Cancel'),
        ),
      ),
    );
  }

  String _favoriteLabel(bool selected) =>
      selected ? 'Remove album from favourites' : 'Add album to favourites';

  ListenBrainzQuery get _listenBrainzAlbum => (
    type: ListenBrainzItemType.album,
    title: widget.album.title,
    artist: widget.album.artist,
    release: null,
  );

  @override
  Widget build(BuildContext context) {
    final album = widget.album;
    final stats = ref
        .watch(listenBrainzStatsProvider(_listenBrainzAlbum))
        .value;
    final favorite = widget.canFavorite
        ? ref.watch(isAlbumFavoriteProvider(album.identity)).value
        : null;
    final dark = CupertinoTheme.brightnessOf(context) == Brightness.dark;
    final colors = (
      dark: dark,
      foreground: dark ? const Color(0xFFF6F0EB) : const Color(0xFF21191E),
      muted: dark ? const Color(0xFFC9B7B5) : const Color(0xFF65515A),
      panel: dark ? const Color(0x22F5DCEB) : const Color(0xBFFFFFFF),
      stroke: dark ? const Color(0x42DBB4BE) : const Color(0x4093677A),
      accent: dark ? const Color(0xFFFF416E) : const Color(0xFFC51949),
    );
    final hasTracks = widget.tracks.isNotEmpty;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: CupertinoPageScaffold(
        child: Stack(
          fit: StackFit.expand,
          children: [
            _AlbumBackdrop(album: album, dark: dark),
            SafeArea(
              bottom: false,
              child: Column(
                children: [
                  _buildToolbar(context, favorite, colors, stats),
                  Expanded(
                    child: CustomScrollView(
                      slivers: [
                        SliverToBoxAdapter(
                          child: _AlbumHeader(
                            album: album,
                            colors: colors,
                            listenBrainz: _listenBrainzAlbum,
                            stats: stats,
                            onArtist: widget.onArtist,
                            onPlay: hasTracks
                                ? () => _play(0, collection: true)
                                : null,
                            onShuffle: hasTracks
                                ? () =>
                                      _play(0, shuffle: true, collection: true)
                                : null,
                            queueAction:
                                hasTracks || widget.loadTracksForQueue != null
                                ? CollectionQueueButton(
                                    tracks: widget.tracks,
                                    loadTracks: widget.loadTracksForQueue,
                                  )
                                : null,
                          ),
                        ),
                        SliverPadding(
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          sliver: _AlbumTracks(
                            tracks: widget.tracks,
                            foreground: colors.foreground,
                            muted: colors.muted,
                            accent: colors.accent,
                            separator: colors.stroke.withValues(
                              alpha: dark ? 0.17 : 0.20,
                            ),
                            onPlay: _play,
                            onMore: _trackOptions,
                          ),
                        ),
                        SliverToBoxAdapter(
                          child: Column(
                            children: [
                              ?widget.footer,
                              const _AlbumBottomClearance(),
                            ],
                          ),
                        ),
                      ],
                    ).withTrackSelection(),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildToolbar(
    BuildContext context,
    bool? favorite,
    _AlbumColors colors,
    ListenBrainzStats? stats,
  ) {
    final favoriteAvailable = !_savingFavorite && favorite != null;
    return Padding(
      padding: const EdgeInsets.only(left: 14, right: 4),
      child: Row(
        children: [
          if (Navigator.of(context).canPop())
            CupertinoButton(
              padding: EdgeInsets.zero,
              onPressed: () => Navigator.of(context).maybePop(),
              child: Row(
                children: [
                  Icon(
                    CupertinoIcons.chevron_left,
                    color: colors.accent,
                    size: 20,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    'Albums',
                    style: TextStyle(color: colors.accent, fontSize: 15),
                  ),
                ],
              ),
            ),
          const Spacer(),
          ?widget.downloadAction,
          ?widget.libraryAction,
          _ToolbarButton(
            label: _favoriteLabel(favorite == true),
            icon: favorite == true
                ? CupertinoIcons.heart_fill
                : CupertinoIcons.heart,
            color: colors.accent,
            fill: colors.panel,
            onPressed: favoriteAvailable ? () => _setFavorite(!favorite) : null,
          ),
          _ToolbarButton(
            label: 'Album options',
            icon: CupertinoIcons.ellipsis,
            color: colors.foreground,
            fill: colors.panel,
            onPressed: () =>
                _showOptions(favoriteAvailable ? favorite : null, stats),
          ),
        ],
      ),
    );
  }
}

typedef _AlbumColors = ({
  bool dark,
  Color foreground,
  Color muted,
  Color panel,
  Color stroke,
  Color accent,
});

class _AlbumHeader extends StatelessWidget {
  const _AlbumHeader({
    required this.album,
    required this.colors,
    required this.listenBrainz,
    required this.stats,
    required this.onArtist,
    required this.onPlay,
    required this.onShuffle,
    this.queueAction,
  });

  final AlbumFavorite album;
  final _AlbumColors colors;
  final ListenBrainzQuery listenBrainz;
  final ListenBrainzStats? stats;
  final VoidCallback? onArtist;
  final VoidCallback? onPlay;
  final VoidCallback? onShuffle;
  final Widget? queueAction;

  @override
  Widget build(BuildContext context) {
    final youtube = album.identity.source == AlbumSource.youtube;
    final size = MediaQuery.sizeOf(context);
    final coverSize = math.min(
      size.width * 0.495,
      math.min(size.height * 0.40, 310.0),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Column(
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              boxShadow: [
                BoxShadow(
                  color: CupertinoColors.black.withValues(
                    alpha: colors.dark ? 0.33 : 0.13,
                  ),
                  blurRadius: 22,
                  offset: const Offset(0, 9),
                ),
              ],
            ),
            child: AlbumArtwork(
              artworkPath: album.artworkPath,
              artworkUrl: album.artworkUrl,
              title: album.title,
              artist: album.artist,
              size: coverSize,
              borderRadius: 18,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            album.title,
            textAlign: TextAlign.center,
            style: CupertinoTheme.of(context).textTheme.textStyle.copyWith(
              fontSize: 27,
              height: 1.12,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.55,
              color: colors.foreground,
            ),
          ),
          _ArtistCredit(
            name: album.artist,
            color: colors.foreground,
            onPressed: onArtist,
          ),
          const SizedBox(height: 4),
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            alignment: WrapAlignment.center,
            spacing: 7,
            children: [
              if (youtube)
                Icon(CupertinoIcons.play_circle, size: 15, color: colors.accent)
              else
                Icon(CupertinoIcons.cloud, size: 15, color: colors.accent),
              Text(
                [
                  youtube ? 'YouTube Music' : 'Google Drive',
                  if (album.year case final year?) '$year',
                ].join(' · '),
                style: CupertinoTheme.of(context).textTheme.textStyle
                    .copyWith(fontSize: 12, color: colors.muted),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _PlaybackButton(
                  label: 'Play',
                  icon: CupertinoIcons.play_fill,
                  foreground: CupertinoColors.white,
                  background: const Color(0xFFE82E59),
                  stroke: const Color(0x46FFB4CC),
                  onPressed: onPlay,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _PlaybackButton(
                  label: 'Shuffle',
                  icon: CupertinoIcons.shuffle,
                  foreground: colors.foreground,
                  background: colors.panel,
                  stroke: colors.stroke.withValues(alpha: 0.14),
                  onPressed: onShuffle,
                ),
              ),
            ],
          ),
          ?queueAction,
          const SizedBox(height: 15),
          AlbumListenBrainzCard(
            album: listenBrainz,
            stats: stats,
            foreground: colors.foreground,
            muted: colors.muted,
            stroke: colors.stroke,
          ),
          const SizedBox(height: 10),
        ],
      ),
    );
  }
}

class _AlbumBottomClearance extends ConsumerWidget {
  const _AlbumBottomClearance();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hasTrack = ref.watch(
      playerStateProvider.select((state) => state.value?.currentTrack != null),
    );
    return SizedBox(
      height: MiniPlayer.bottomClearance(context, hasTrack: hasTrack),
    );
  }
}

class _AlbumBackdrop extends StatelessWidget {
  const _AlbumBackdrop({required this.album, required this.dark});

  final AlbumFavorite album;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: dark
                  ? const [
                      Color(0xFF251A1E),
                      Color(0xFF161315),
                      Color(0xFF111116),
                    ]
                  : const [
                      Color(0xFFF8EAE5),
                      Color(0xFFF7F2F4),
                      Color(0xFFF2EEF8),
                    ],
            ),
          ),
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              center: const Alignment(-1.0, -1.02),
              radius: 1.05,
              colors: [
                dark ? const Color(0xBF714122) : const Color(0x60F4B89C),
                const Color(0x00714122),
              ],
            ),
          ),
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              center: const Alignment(0.94, -0.98),
              radius: 0.95,
              colors: [
                dark ? const Color(0xBB312240) : const Color(0x60C5ADEA),
                const Color(0x00312240),
              ],
            ),
          ),
        ),
        if (album.artworkPath != null || album.artworkUrl != null)
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: MediaQuery.sizeOf(context).width,
            child: Opacity(
              opacity: dark ? 0.24 : 0.12,
              child: ShaderMask(
                blendMode: BlendMode.dstIn,
                shaderCallback: (bounds) => const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [CupertinoColors.white, CupertinoColors.transparent],
                ).createShader(bounds),
                child: ArtworkBackdrop(
                  artworkPath: album.artworkPath,
                  artworkUrl: album.artworkUrl,
                  overlay: const BoxDecoration(),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _ToolbarButton extends StatelessWidget {
  const _ToolbarButton({
    required this.label,
    required this.icon,
    required this.color,
    required this.fill,
    required this.onPressed,
  });

  final String label;
  final IconData icon;
  final Color color;
  final Color fill;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => CupertinoButton(
    padding: EdgeInsets.zero,
    minimumSize: const Size.square(44),
    onPressed: onPressed,
    child: Semantics(
      label: label,
      child: DecoratedBox(
        decoration: BoxDecoration(color: fill, shape: BoxShape.circle),
        child: SizedBox.square(
          dimension: 28,
          child: Icon(icon, size: 17, color: color),
        ),
      ),
    ),
  );
}

class _ArtistCredit extends StatelessWidget {
  const _ArtistCredit({
    required this.name,
    required this.color,
    required this.onPressed,
  });

  final String? name;
  final Color color;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final label = Text(
      name ?? 'Unknown Artist',
      textAlign: TextAlign.center,
      style: TextStyle(fontSize: 16, color: color),
    );
    if (onPressed == null) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: label,
      );
    }
    return CupertinoButton(
      padding: const EdgeInsets.symmetric(vertical: 1),
      minimumSize: const Size(44, 26),
      onPressed: onPressed,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(child: label),
          const SizedBox(width: 3),
          Icon(CupertinoIcons.chevron_right, size: 12, color: color),
        ],
      ),
    );
  }
}

class _PlaybackButton extends StatelessWidget {
  const _PlaybackButton({
    required this.label,
    required this.icon,
    required this.foreground,
    required this.background,
    required this.stroke,
    required this.onPressed,
  });

  final String label;
  final IconData icon;
  final Color foreground;
  final Color background;
  final Color stroke;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => CupertinoButton(
    padding: EdgeInsets.zero,
    minimumSize: const Size(0, 42),
    onPressed: onPressed,
    child: Opacity(
      opacity: onPressed == null ? 0.5 : 1,
      child: Container(
        width: double.infinity,
        constraints: const BoxConstraints(minHeight: 40),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
        decoration: BoxDecoration(
          color: background,
          border: Border.all(color: stroke, width: 0.7),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 9,
          children: [
            Icon(icon, size: 18, color: foreground),
            Text(
              label,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: foreground,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    ),
  );
}

class _AlbumTracks extends ConsumerWidget {
  const _AlbumTracks({
    required this.tracks,
    required this.foreground,
    required this.muted,
    required this.accent,
    required this.separator,
    required this.onPlay,
    required this.onMore,
  });

  final List<Track> tracks;
  final Color foreground;
  final Color muted;
  final Color accent;
  final Color separator;
  final ValueChanged<int> onPlay;
  final void Function(Track, int) onMore;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentTrackId = ref.watch(
      playerStateProvider.select((state) => state.value?.currentTrack?.id),
    );
    return SliverList.builder(
      itemCount: tracks.length,
      itemBuilder: (context, index) {
        final track = tracks[index];
        final selection = TrackSelectionScope.rowOf(
          context,
          track,
          occurrence: index,
        );
        final selecting = selection?.active == true;
        final disc = track.discNumber;
        final showDisc =
            disc != null &&
            (index == 0 ? disc > 1 : tracks[index - 1].discNumber != disc);
        final active = track.id == currentTrackId;
        final duration = Duration(milliseconds: track.durationMs);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (showDisc)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 5),
                child: Text(
                  'Disc $disc',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: muted,
                  ),
                ),
              ),
            Row(
              children: [
                Expanded(
                  child: GestureDetector(
                    onLongPress: selection?.toggle,
                    child: Semantics(
                      selected: selecting ? selection!.selected : active,
                      child: CupertinoButton(
                        padding: EdgeInsets.zero,
                        minimumSize: const Size(0, 36),
                        onPressed:
                            selection?.tapOr(() => onPlay(index)) ??
                            () => onPlay(index),
                        child: Row(
                          children: [
                            SizedBox(
                              width: 30,
                              child: active
                                  ? Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.end,
                                      children: [
                                        for (final height in [7.0, 13.0, 9.0])
                                          Container(
                                            width: 3,
                                            height: height,
                                            margin: const EdgeInsets.only(
                                              right: 2,
                                            ),
                                            decoration: BoxDecoration(
                                              color: accent,
                                              borderRadius:
                                                  BorderRadius.circular(2),
                                            ),
                                          ),
                                      ],
                                    )
                                  : Text(
                                      '${track.trackNumber ?? index + 1}',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        fontSize: 13,
                                        color: muted,
                                      ),
                                    ),
                            ),
                            const SizedBox(width: 4),
                            Expanded(
                              child: TrackTitle(
                                track: track,
                                maxLines: 2,
                                style: TextStyle(
                                  fontSize: 14,
                                  color: active ? accent : foreground,
                                  fontWeight: active
                                      ? FontWeight.w600
                                      : FontWeight.w400,
                                ),
                              ),
                            ),
                            if (track.durationMs > 0) ...[
                              const SizedBox(width: 8),
                              Text(
                                '${duration.inMinutes}:${(duration.inSeconds % 60).toString().padLeft(2, '0')}',
                                style: TextStyle(fontSize: 12, color: muted),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                if (selecting)
                  SizedBox(width: 36, child: selection!.indicator)
                else
                  CupertinoButton(
                    padding: EdgeInsets.zero,
                    minimumSize: const Size.square(36),
                    onPressed: () => onMore(track, index),
                    child: Semantics(
                      label: 'Options for ${track.title}',
                      child: Icon(
                        CupertinoIcons.ellipsis,
                        size: 17,
                        color: muted,
                      ),
                    ),
                  ),
              ],
            ),
            if (index < tracks.length - 1)
              SizedBox(height: 0.6, child: ColoredBox(color: separator)),
          ],
        );
      },
    );
  }
}
