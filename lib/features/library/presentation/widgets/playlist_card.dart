import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/bootstrap/providers.dart';
import '../../domain/entities/music_entities.dart';
import '../../../playlists/domain/entities/playlist.dart';
import 'album_artwork.dart';

class PlaylistCard extends ConsumerWidget {
  final Playlist playlist;
  final VoidCallback onTap;
  final double artworkAspectRatio;

  const PlaylistCard({
    super.key,
    required this.playlist,
    required this.onTap,
    this.artworkAspectRatio = 1,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = CupertinoTheme.brightnessOf(context) == Brightness.dark;

    final hasCover = playlist.artworkPath?.isNotEmpty == true;
    final tracks = hasCover
        ? const <Track>[]
        : ref.watch(playlistTracksProvider(playlist.id)).asData?.value ??
              const <Track>[];

    return CupertinoButton(
      padding: EdgeInsets.zero,
      minSize: 0,
      onPressed: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          AspectRatio(
            aspectRatio: artworkAspectRatio,
            child: PlaylistArtwork(playlist: playlist, tracks: tracks),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Flexible(
                child: Text(
                  playlist.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    letterSpacing: -0.2,
                    color: CupertinoColors.label.resolveFrom(context),
                  ),
                ),
              ),
              if (playlist.youtubePlaylistId != null) ...[
                const SizedBox(width: 5),
                Icon(
                  CupertinoIcons.arrow_2_circlepath,
                  size: 15,
                  color: CupertinoColors.secondaryLabel.resolveFrom(context),
                  semanticLabel: 'Synced with YouTube Music',
                ),
              ],
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '${playlist.trackCount} ${playlist.trackCount == 1 ? 'song' : 'songs'}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w400,
              color: isDark
                  ? CupertinoColors.white.withOpacity(0.6)
                  : CupertinoColors.secondaryLabel,
            ),
          ),
        ],
      ),
    );
  }
}

class PlaylistArtwork extends StatelessWidget {
  const PlaylistArtwork({
    super.key,
    required this.playlist,
    required this.tracks,
    this.size = double.infinity,
  });

  final Playlist playlist;
  final List<Track> tracks;
  final double size;

  @override
  Widget build(BuildContext context) {
    const radius = 16.0;
    final customPath = playlist.artworkPath;
    if (customPath != null && customPath.isNotEmpty) {
      return AlbumArtwork(
        artworkPath: customPath,
        title: playlist.name,
        size: size,
        borderRadius: radius,
      );
    }

    final covers = <({String? path, String? url})>{};
    for (final track in tracks) {
      if (track.artworkPath case final path? when path.isNotEmpty) {
        covers.add((path: path, url: null));
      } else if (track.artworkUrl case final url? when url.isNotEmpty) {
        covers.add((path: null, url: url));
      }
      if (covers.length == 4) break;
    }

    if (covers.length < 4) {
      final cover = covers.firstOrNull;
      return AlbumArtwork(
        artworkPath: cover?.path,
        artworkUrl: cover?.url,
        title: playlist.name,
        size: size,
        borderRadius: radius,
      );
    }

    final tiles = [
      for (final cover in covers)
        Expanded(
          child: AlbumArtwork(
            artworkPath: cover.path,
            artworkUrl: cover.url,
            size: double.infinity,
            borderRadius: 0,
          ),
        ),
    ];
    return SizedBox(
      width: size.isFinite ? size : null,
      height: size.isFinite ? size : null,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: Column(
          children: [
            Expanded(
              child: Row(
                children: [tiles[0], const SizedBox(width: 2), tiles[1]],
              ),
            ),
            const SizedBox(height: 2),
            Expanded(
              child: Row(
                children: [tiles[2], const SizedBox(width: 2), tiles[3]],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
