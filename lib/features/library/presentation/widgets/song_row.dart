import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';

import '../../../../core/constants/app_constants.dart';
import '../../domain/entities/music_entities.dart';
import 'album_artwork.dart';
import 'home_surfaces.dart';
import 'track_selection.dart';
import '../../../cache/presentation/track_title.dart';

class SongRow extends StatelessWidget {
  final Track track;
  final bool isPlaying;
  final VoidCallback onTap;
  final VoidCallback? onMore;
  final VoidCallback? onLongPress;
  final int? trackNumber;
  final bool compact;
  final String? subtitle;
  final double artworkSize;
  final EdgeInsetsGeometry? padding;
  final Object? selectionOccurrence;

  const SongRow({
    super.key,
    required this.track,
    this.isPlaying = false,
    required this.onTap,
    this.onMore,
    this.onLongPress,
    this.trackNumber,
    this.compact = false,
    this.subtitle,
    this.artworkSize = 52,
    this.padding,
    this.selectionOccurrence,
  });

  String _formatDuration(int ms) {
    if (ms <= 0) return '--:--';
    final duration = Duration(milliseconds: ms);
    final minutes = duration.inMinutes;
    final seconds = duration.inSeconds % 60;
    return '$minutes:${seconds.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final selection = TrackSelectionScope.rowOf(
      context,
      track,
      occurrence: selectionOccurrence,
    );
    final selecting = selection?.active == true;
    final isDark = CupertinoTheme.brightnessOf(context) == Brightness.dark;
    final artist = track.artistName ?? 'Unknown Artist';
    final album = track.displayAlbumName;
    final showAlbumOnOwnLine =
        !compact &&
        subtitle == null &&
        track.youtubeVideoId != null &&
        album != null;
    final detail =
        subtitle ??
        (compact
            ? track.artistName
            : showAlbumOnOwnLine || album == null
            ? artist
            : '$artist · $album');
    final detailColor = compact
        ? homeSecondaryColor(context)
        : isDark
        ? CupertinoColors.white.withOpacity(0.6)
        : CupertinoColors.black.withOpacity(0.6);
    final activeColor = compact
        ? homeActionColor(context)
        : CupertinoColors.systemPink;

    return Semantics(
      selected: selecting ? selection!.selected : null,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: selection?.tapOr(onTap) ?? onTap,
        onLongPress:
            selection?.toggle ??
            () {
              HapticFeedback.mediumImpact();
              if (onLongPress != null) {
                onLongPress!();
              } else if (onMore != null) {
                onMore!();
              }
            },
        child: Padding(
          padding:
              padding ??
              EdgeInsets.symmetric(
                horizontal: compact ? AppSpacing.lg : AppSpacing.md,
                vertical: compact ? AppSpacing.xxs : AppSpacing.sm,
              ),
          child: Row(
            children: [
              if (trackNumber != null)
                Container(
                  width: 32,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    '$trackNumber',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w400,
                      color: isDark
                          ? CupertinoColors.white.withOpacity(0.5)
                          : CupertinoColors.black.withOpacity(0.5),
                    ),
                  ),
                )
              else
                Padding(
                  padding: const EdgeInsets.only(right: 16.0),
                  child: ExcludeSemantics(
                    child: AlbumArtwork(
                      artworkPath: track.artworkPath,
                      artworkUrl: track.artworkUrl,
                      title: track.title,
                      artist: track.artistName,
                      size: artworkSize,
                      borderRadius: 10.0,
                    ),
                  ),
                ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        if (isPlaying)
                          Padding(
                            padding: const EdgeInsets.only(right: 6.0),
                            child: Icon(
                              CupertinoIcons.speaker_2_fill,
                              size: 14,
                              color: activeColor,
                            ),
                          ),
                        Expanded(
                          child: TrackTitle(
                            track: track,
                            maxLines: 1,
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: isPlaying
                                  ? FontWeight.w600
                                  : FontWeight.w500,
                              letterSpacing: -0.2,
                              color: isPlaying
                                  ? activeColor
                                  : (isDark
                                        ? CupertinoColors.white
                                        : CupertinoColors.black),
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (detail != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        detail,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w400,
                          color: detailColor,
                        ),
                      ),
                    ],
                    if (showAlbumOnOwnLine)
                      Text(
                        album,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12, color: detailColor),
                      ),
                  ],
                ),
              ),
              if (!compact) ...[
                const SizedBox(width: 12),
                Text(
                  _formatDuration(track.durationMs),
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w400,
                    color: isDark
                        ? CupertinoColors.white.withOpacity(0.4)
                        : CupertinoColors.black.withOpacity(0.4),
                  ),
                ),
              ],
              if (selecting)
                SizedBox(width: 44, child: selection!.indicator)
              else if (onMore != null)
                Semantics(
                  label: 'More options for ${track.title}',
                  child: CupertinoButton(
                    padding: EdgeInsets.zero,
                    minimumSize: const Size.square(44),
                    onPressed: onMore,
                    child: Icon(
                      CupertinoIcons.ellipsis,
                      size: 20,
                      color: isDark
                          ? CupertinoColors.white.withOpacity(0.4)
                          : CupertinoColors.black.withOpacity(0.4),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
