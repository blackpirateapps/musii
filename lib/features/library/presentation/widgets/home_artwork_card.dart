import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/music_entities.dart';
import 'album_artwork.dart';
import 'home_surfaces.dart';
import 'track_overflow_sheet.dart';
import '../../../cache/presentation/track_title.dart';

class HomeArtworkCard extends ConsumerWidget {
  final Track? track;
  final Album? album;
  final String title;
  final String? subtitle;
  final String? artworkUrl;
  final bool circularArtwork;
  final String? artworkPath;
  final VoidCallback onTap;
  final VoidCallback? onMore;
  final double width;
  final TrackActionContext trackContext;

  const HomeArtworkCard({
    super.key,
    this.track,
    this.album,
    required this.title,
    this.subtitle,
    this.artworkUrl,
    this.circularArtwork = false,
    this.artworkPath,
    required this.onTap,
    this.onMore,
    this.width = 132.0,
    this.trackContext = TrackActionContext.library,
  });

  factory HomeArtworkCard.fromTrack({
    Key? key,
    required Track track,
    required VoidCallback onTap,
    VoidCallback? onMore,
    String? subtitle,
    double width = 132.0,
    TrackActionContext trackContext = TrackActionContext.library,
  }) {
    return HomeArtworkCard(
      key: key,
      track: track,
      title: track.title,
      subtitle: subtitle ?? track.artistName,
      artworkUrl: track.artworkUrl,
      artworkPath: track.artworkPath,
      onTap: onTap,
      onMore: onMore,
      width: width,
      trackContext: trackContext,
    );
  }

  factory HomeArtworkCard.fromAlbum({
    Key? key,
    required Album album,
    required VoidCallback onTap,
    double width = 132.0,
  }) {
    return HomeArtworkCard(
      key: key,
      album: album,
      title: album.title,
      subtitle: album.artistName ?? 'Unknown Artist',
      artworkPath: album.artworkPath,
      onTap: onTap,
      width: width,
      trackContext: TrackActionContext.album,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return CupertinoButton(
      padding: EdgeInsets.zero,
      onPressed: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onLongPress:
            onMore ??
            (track == null
                ? null
                : () {
                    HapticFeedback.mediumImpact();
                    showTrackActionSheet(
                      context: context,
                      track: track!,
                      ref: ref,
                      trackContext: trackContext,
                    );
                  }),
        child: SizedBox(
          width: width,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              ExcludeSemantics(
                child: AlbumArtwork(
                  artworkPath: artworkPath,
                  artworkUrl: artworkUrl,
                  title: title,
                  artist: track?.artistName ?? subtitle,
                  size: width,
                  borderRadius: circularArtwork ? width / 2 : 14,
                ),
              ),
              const SizedBox(height: 4),
              TrackTitle(
                track: track,
                title: title,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  letterSpacing: -0.2,
                  color: CupertinoColors.label.resolveFrom(context),
                ),
              ),
              if (subtitle case final detail?)
                Text(
                  detail,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    color: homeSecondaryColor(context),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
