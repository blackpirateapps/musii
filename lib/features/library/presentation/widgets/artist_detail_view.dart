import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../app/bootstrap/providers.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/services/url_launcher_service.dart';
import '../../../listenbrainz/data/listenbrainz_api.dart';
import '../../../listenbrainz/presentation/listenbrainz_links.dart';
import '../../../listenbrainz/presentation/listenbrainz_providers.dart';
import '../../../playback/presentation/widgets/mini_player.dart';
import '../../domain/entities/music_entities.dart';
import 'album_artwork.dart';
import 'home_surfaces.dart';
import 'song_row.dart';
import 'track_selection.dart';

const artistSongPreviewCount = 3;
const _primaryPlayColor = Color(0xFFD61555);

class ArtistDetailView extends ConsumerWidget {
  const ArtistDetailView({
    super.key,
    required this.name,
    required this.slivers,
    this.artworkPath,
    this.artworkUrl,
    this.summary,
    this.sourceUrl,
    this.onPlay,
    this.onShuffle,
  });

  final String name;
  final List<Widget> slivers;
  final String? artworkPath;
  final String? artworkUrl;
  final String? summary;
  final Uri? sourceUrl;
  final VoidCallback? onPlay;
  final VoidCallback? onShuffle;

  void _showOptions(BuildContext context, ListenBrainzStats? stats) {
    showCupertinoModalPopup<void>(
      context: context,
      builder: (sheetContext) => CupertinoActionSheet(
        title: Text(name),
        actions: [
          CupertinoActionSheetAction(
            onPressed: () {
              Navigator.pop(sheetContext);
              openListenBrainzItem(
                context,
                listenBrainzArtistQuery(name),
                mbid: stats?.mbid,
              );
            },
            child: const Text('View on ListenBrainz'),
          ),
          if (sourceUrl case final url?)
            CupertinoActionSheetAction(
              onPressed: () {
                Navigator.pop(sheetContext);
                _openLink(context, url);
              },
              child: const Text('View on YouTube Music'),
            ),
        ],
        cancelButton: CupertinoActionSheetAction(
          onPressed: () => Navigator.pop(sheetContext),
          child: const Text('Cancel'),
        ),
      ),
    );
  }

  Future<void> _openLink(BuildContext context, Uri url) async {
    final opened = await const DefaultUrlLauncherService().launch(url);
    if (opened || !context.mounted) return;
    await showArtistError(context, 'Could not open the artist link.');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stats = ref
        .watch(listenBrainzStatsProvider(listenBrainzArtistQuery(name)))
        .value;
    final dark = CupertinoTheme.brightnessOf(context) == Brightness.dark;
    final base = dark ? const Color(0xFF0D0D1B) : const Color(0xFFFFFAFC);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: CupertinoPageScaffold(
        backgroundColor: base,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: 500,
              child: RepaintBoundary(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      center: const Alignment(1, -1),
                      radius: 1.28,
                      colors: [
                        dark
                            ? const Color(0xFF142653)
                            : const Color(0xFFDDE5FA),
                        base.withValues(alpha: 0),
                      ],
                    ),
                  ),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: RadialGradient(
                        center: const Alignment(-1, -0.8),
                        radius: 1.24,
                        colors: [
                          dark
                              ? const Color(0xFF710C36)
                              : const Color(0xFFF7CCDE),
                          base.withValues(alpha: 0),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            SafeArea(
              bottom: false,
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 840),
                  child: Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.xs,
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            if (Navigator.canPop(context))
                              Flexible(
                                child: CupertinoNavigationBarBackButton(
                                  previousPageTitle: 'Artists',
                                  color: homeActionColor(context),
                                  onPressed: () => Navigator.maybePop(context),
                                ),
                              )
                            else
                              const SizedBox.shrink(),
                            HomeIconButton(
                              label: 'Artist options',
                              onPressed: () => _showOptions(context, stats),
                              child: Icon(
                                CupertinoIcons.ellipsis,
                                size: 23,
                                color: homeSecondaryColor(context),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: CustomScrollView(
                          physics: const BouncingScrollPhysics(),
                          slivers: [
                            SliverToBoxAdapter(
                              child: _buildHeader(
                                context,
                                dark,
                                stats?.listens,
                              ),
                            ),
                            ...slivers,
                            const SliverToBoxAdapter(
                              child: _ArtistBottomClearance(),
                            ),
                          ],
                        ).withTrackSelection(),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context, bool dark, int? listens) {
    final portrait = (MediaQuery.sizeOf(context).width * 0.31).clamp(
      106.0,
      152.0,
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
      child: Column(
        children: [
          ExcludeSemantics(
            child: AlbumArtwork(
              artworkPath: artworkPath,
              artworkUrl: artworkUrl,
              title: name,
              artist: name,
              size: portrait,
              borderRadius: portrait / 2,
            ),
          ),
          const SizedBox(height: 8),
          Semantics(
            header: true,
            child: Text(
              name,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 36,
                fontWeight: FontWeight.w800,
                height: 1.08,
                letterSpacing: -1,
                color: CupertinoColors.label.resolveFrom(context),
              ),
            ),
          ),
          if (summary case final detail? when detail.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              detail,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 15,
                color: homeSecondaryColor(context),
              ),
            ),
          ],
          if (listens != null) _ArtistListens(count: listens),
          const SizedBox(height: 14),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 360),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final foreground = CupertinoColors.label.resolveFrom(context);
                final play = _ArtistPlayButton(
                  label: 'Play',
                  icon: CupertinoIcons.play_fill,
                  foreground: CupertinoColors.white,
                  fill: _primaryPlayColor,
                  onPressed: onPlay,
                );
                final shuffle = _ArtistPlayButton(
                  label: 'Shuffle',
                  icon: CupertinoIcons.shuffle,
                  foreground: foreground,
                  fill: dark
                      ? const Color(0x1AFFFFFF)
                      : const Color(0x80FFFFFF),
                  stroke: dark
                      ? const Color(0x54FFFFFF)
                      : const Color(0x40936980),
                  onPressed: onShuffle,
                );
                if (constraints.maxWidth <
                    MediaQuery.textScalerOf(context).scale(15) * 17) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [play, const SizedBox(height: 8), shuffle],
                  );
                }
                return Row(
                  children: [
                    Expanded(child: play),
                    const SizedBox(width: 10),
                    Expanded(child: shuffle),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _ArtistListens extends StatelessWidget {
  const _ArtistListens({required this.count});
  final int count;

  @override
  Widget build(BuildContext context) {
    final formatted = NumberFormat.decimalPattern(
      Localizations.localeOf(context).toString(),
    ).format(count);
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Text(
        'ListenBrainz · $formatted ${count == 1 ? 'global listen' : 'global listens'}',
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 14, color: homeSecondaryColor(context)),
      ),
    );
  }
}

class _ArtistPlayButton extends StatelessWidget {
  const _ArtistPlayButton({
    required this.label,
    required this.icon,
    required this.foreground,
    required this.fill,
    required this.onPressed,
    this.stroke,
  });

  final String label;
  final IconData icon;
  final Color foreground;
  final Color fill;
  final Color? stroke;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => Opacity(
    opacity: onPressed == null ? 0.5 : 1,
    child: CupertinoButton(
      padding: EdgeInsets.zero,
      onPressed: onPressed,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: fill,
          borderRadius: BorderRadius.circular(AppRadii.circular),
          border: stroke == null ? null : Border.all(color: stroke!),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: 44,
            minWidth: double.infinity,
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, color: foreground, size: 18),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    label,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: foreground,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class ArtistTrackSliver extends ConsumerWidget {
  const ArtistTrackSliver({
    super.key,
    required this.tracks,
    required this.onPlay,
    required this.onMore,
    this.limit,
  });

  final List<Track> tracks;
  final ValueChanged<int> onPlay;
  final void Function(BuildContext context, int index) onMore;
  final int? limit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (currentId, currentAlbum) = ref.watch(
      currentTrackDetailsProvider.select(
        (details) => (details.track?.id, details.album),
      ),
    );
    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
      sliver: SliverList.builder(
        itemCount: tracks.length.clamp(0, limit ?? tracks.length),
        itemBuilder: (context, index) {
          final track = tracks[index];
          final active = track.id == currentId;
          return SongRow(
            key: ValueKey(track.id),
            track: track,
            artworkSize: 40,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
            subtitle:
                track.displayAlbumName ??
                (active ? currentAlbum : null) ??
                track.artistName,
            isPlaying: active,
            onTap: () => onPlay(index),
            onMore: () => onMore(context, index),
          );
        },
      ),
    );
  }
}

class ArtistSongsPage extends StatelessWidget {
  const ArtistSongsPage({super.key, required this.name, required this.songs});

  final String name;
  final ArtistTrackSliver songs;

  @override
  Widget build(BuildContext context) => CupertinoPageScaffold(
    navigationBar: CupertinoNavigationBar(
      middle: Text('Songs by $name', overflow: TextOverflow.ellipsis),
    ),
    child: SafeArea(
      bottom: false,
      child: CustomScrollView(
        slivers: [
          songs,
          const SliverToBoxAdapter(child: _ArtistBottomClearance()),
        ],
      ).withTrackSelection(),
    ),
  );
}

class _ArtistBottomClearance extends ConsumerWidget {
  const _ArtistBottomClearance();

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

Future<void> showArtistError(BuildContext context, String message) =>
    showCupertinoDialog<void>(
      context: context,
      builder: (context) => CupertinoAlertDialog(
        content: Text(message),
        actions: [
          CupertinoDialogAction(
            onPressed: () => Navigator.pop(context),
            child: const Text('OK'),
          ),
        ],
      ),
    );
