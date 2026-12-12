import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/bootstrap/providers.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../jam/presentation/jam_providers.dart';
import '../../domain/entities/music_entities.dart';
import 'album_artwork.dart';
import 'home_surfaces.dart';
import '../../../cache/presentation/track_title.dart';

class ContinueListeningCard extends ConsumerWidget {
  const ContinueListeningCard({
    super.key,
    required this.track,
    this.savedPosition,
  });

  final Track track;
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
    final room = ref.watch(jamControlsProvider).value;
    final enabled = room?.joined != true || (isCurrent && room!.transport);

    Future<void> toggle() async {
      final jam = ref.read(jamControllerProvider);
      final now = ref.read(playerStateProvider).value;
      final current = now?.currentTrack?.id == track.id;
      if (jam?.joined == true && (!current || !jam!.controlsPlayback)) return;
      final playback = ref.read(playbackRepositoryProvider);
      if (!current) {
        await playback.playTrack(
          track,
          initialPosition: savedPosition ?? Duration.zero,
        );
      } else if (now!.isPlaying) {
        await playback.pause();
      } else {
        await playback.resume();
      }
    }

    return HomeSurface(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xs),
        child: Row(
          children: [
            ExcludeSemantics(
              child: AlbumArtwork(
                artworkPath: track.artworkPath,
                artworkUrl: track.artworkUrl,
                title: track.title,
                artist: track.artistName,
                size: 66,
                borderRadius: AppRadii.card,
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TrackTitle(
                    track: track,
                    maxLines: 2,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (track.artistName case final artist?)
                    Text(
                      artist,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14,
                        color: homeSecondaryColor(context),
                      ),
                    ),
                ],
              ),
            ),
            HomeIconButton(
              label: isPlaying
                  ? 'Pause ${track.title}'
                  : '${failed ? 'Retry' : 'Play'} ${track.title}',
              onPressed: enabled && !isBuffering ? toggle : null,
              child: HomePlayIcon(playing: isPlaying, loading: isBuffering),
            ),
          ],
        ),
      ),
    );
  }
}
