import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/bootstrap/providers.dart';
import '../../../lyrics/presentation/pages/lyrics_sheet.dart';
import '../../domain/entities/music_entities.dart';
import '../pages/album_detail_page.dart';
import '../pages/artist_detail_page.dart';
import 'audio_info_sheet.dart';

enum TrackActionContext {
  queue,
  nowPlaying,
  library,
  album,
  artist,
  playlist,
  search,
  favorites,
}

Future<void> showTrackActionSheet({
  required BuildContext context,
  required Track track,
  required WidgetRef ref,
  TrackActionContext trackContext = TrackActionContext.library,
  String? queueItemId,
  int? queueIndex,
  VoidCallback? onPlay,
  VoidCallback? onRemovedFromQueue,
  VoidCallback? onRemoveFromPlaylist,
}) async {
  final isDownloaded = track.isPinnedOffline && track.isCached;

  if (!context.mounted) return;

  await showCupertinoModalPopup<void>(
    context: context,
    builder: (ctx) => CupertinoActionSheet(
      title: Text(
        track.title,
        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
      ),
      message: Text(
        '${track.artistName ?? 'Unknown Artist'} · ${track.albumName ?? 'Unknown Album'}',
      ),
      actions: [
        if (trackContext == TrackActionContext.queue) ...[
          CupertinoActionSheetAction(
            onPressed: () {
              Navigator.pop(ctx);
              HapticFeedback.lightImpact();
              if (queueItemId != null) {
                ref
                    .read(playbackRepositoryProvider)
                    .skipToQueueItemById(queueItemId);
              } else if (queueIndex != null) {
                ref
                    .read(playbackRepositoryProvider)
                    .skipToQueueItem(queueIndex);
              } else {
                ref.read(playbackRepositoryProvider).playTrack(track);
              }
            },
            child: const Text('Play Now'),
          ),
          CupertinoActionSheetAction(
            onPressed: () {
              Navigator.pop(ctx);
              HapticFeedback.lightImpact();
              ref.read(playbackRepositoryProvider).playNext(track);
            },
            child: const Text('Play Next'),
          ),
          CupertinoActionSheetAction(
            isDestructiveAction: true,
            onPressed: () {
              Navigator.pop(ctx);
              HapticFeedback.mediumImpact();
              if (queueItemId != null) {
                ref
                    .read(playbackRepositoryProvider)
                    .removeQueueItem(queueItemId);
              } else if (queueIndex != null) {
                ref
                    .read(playbackRepositoryProvider)
                    .removeFromQueue(queueIndex);
              }
              onRemovedFromQueue?.call();
            },
            child: const Text('Remove from Queue'),
          ),
        ] else if (trackContext == TrackActionContext.nowPlaying) ...[
          CupertinoActionSheetAction(
            onPressed: () {
              Navigator.pop(ctx);
              HapticFeedback.lightImpact();
              ref.read(playbackRepositoryProvider).playNext(track);
            },
            child: const Text('Play Next'),
          ),
          CupertinoActionSheetAction(
            onPressed: () {
              Navigator.pop(ctx);
              HapticFeedback.lightImpact();
              ref.read(playbackRepositoryProvider).playLast(track);
            },
            child: const Text('Add to Queue'),
          ),
        ] else ...[
          CupertinoActionSheetAction(
            onPressed: () {
              Navigator.pop(ctx);
              HapticFeedback.lightImpact();
              if (onPlay != null) {
                onPlay();
              } else {
                ref.read(playbackRepositoryProvider).playTrack(track);
              }
            },
            child: const Text('Play'),
          ),
          CupertinoActionSheetAction(
            onPressed: () {
              Navigator.pop(ctx);
              HapticFeedback.lightImpact();
              ref.read(playbackRepositoryProvider).playNext(track);
            },
            child: const Text('Play Next'),
          ),
          CupertinoActionSheetAction(
            onPressed: () {
              Navigator.pop(ctx);
              HapticFeedback.lightImpact();
              ref.read(playbackRepositoryProvider).playLast(track);
            },
            child: const Text('Add to Queue'),
          ),
        ],
        if (onRemoveFromPlaylist != null)
          CupertinoActionSheetAction(
            isDestructiveAction: true,
            onPressed: () {
              Navigator.pop(ctx);
              onRemoveFromPlaylist();
            },
            child: const Text('Remove from Playlist'),
          ),
        Consumer(
          builder: (_, favoriteRef, _) {
            final favorite = favoriteRef.watch(
              isTrackFavoriteProvider(track.id),
            );
            return favorite.when(
              loading: () => const Padding(
                padding: EdgeInsets.all(16),
                child: Center(child: Text('Checking favorite…')),
              ),
              error: (_, _) => const Padding(
                padding: EdgeInsets.all(16),
                child: Center(child: Text('Favorite status unavailable')),
              ),
              data: (isFavorite) => CupertinoActionSheetAction(
                onPressed: () async {
                  final repository = favoriteRef.read(
                    favoriteRepositoryProvider,
                  );
                  Navigator.pop(ctx);
                  await HapticFeedback.lightImpact();
                  await repository.setFavorite(track.id, !isFavorite);
                },
                child: Text(isFavorite ? 'Remove from Favorites' : 'Favorite'),
              ),
            );
          },
        ),
        CupertinoActionSheetAction(
          onPressed: () {
            Navigator.pop(ctx);
            HapticFeedback.lightImpact();
            _showAddToPlaylistDialog(context, track, ref);
          },
          child: const Text('Add to Playlist...'),
        ),
        if (track.driveFileId != null)
          CupertinoActionSheetAction(
            onPressed: () async {
              Navigator.pop(ctx);
              await HapticFeedback.lightImpact();
              if (!context.mounted) return;
              final cacheRepo = ref.read(cacheRepositoryProvider);
              final result = isDownloaded
                  ? await cacheRepo.unpinTrackOffline(track.id)
                  : await cacheRepo.pinTrackOffline(track.id);
              final failure = result.failureOrNull;
              if (failure == null || !context.mounted) return;
              await showCupertinoDialog<void>(
                context: context,
                builder: (dialogContext) => CupertinoAlertDialog(
                  title: const Text('Could Not Update Offline Download'),
                  content: Text(failure.message),
                  actions: [
                    CupertinoDialogAction(
                      onPressed: () => Navigator.pop(dialogContext),
                      child: const Text('OK'),
                    ),
                  ],
                ),
              );
            },
            child: Text(
              isDownloaded ? 'Remove Offline Download' : 'Download for Offline',
            ),
          ),
        if (track.albumId != null && trackContext != TrackActionContext.album)
          CupertinoActionSheetAction(
            onPressed: () {
              Navigator.pop(ctx);
              HapticFeedback.lightImpact();
              Navigator.of(context).push(
                CupertinoPageRoute(
                  builder: (_) => AlbumDetailPage(albumId: track.albumId!),
                ),
              );
            },
            child: const Text('View Album'),
          ),
        if (track.artistId != null && trackContext != TrackActionContext.artist)
          CupertinoActionSheetAction(
            onPressed: () {
              Navigator.pop(ctx);
              HapticFeedback.lightImpact();
              Navigator.of(context).push(
                CupertinoPageRoute(
                  builder: (_) => ArtistDetailPage(artistId: track.artistId!),
                ),
              );
            },
            child: const Text('View Artist'),
          ),
        CupertinoActionSheetAction(
          onPressed: () {
            Navigator.pop(ctx);
            HapticFeedback.lightImpact();
            showLyricsSheet(
              context,
              track,
              followPlayback: trackContext == TrackActionContext.nowPlaying,
            );
          },
          child: const Text('Lyrics'),
        ),
        CupertinoActionSheetAction(
          onPressed: () {
            Navigator.pop(ctx);
            HapticFeedback.lightImpact();
            showAudioInfoSheet(context, track);
          },
          child: const Text('Audio Information'),
        ),
      ],
      cancelButton: CupertinoActionSheetAction(
        isDefaultAction: true,
        onPressed: () => Navigator.pop(ctx),
        child: const Text('Cancel'),
      ),
    ),
  );
}

void _showAddToPlaylistDialog(
  BuildContext context,
  Track track,
  WidgetRef ref,
) {
  final playlistsAsync = ref.read(playlistsProvider);
  playlistsAsync.whenData((playlists) {
    showCupertinoModalPopup<void>(
      context: context,
      builder: (ctx) => CupertinoActionSheet(
        title: const Text('Add to Playlist'),
        message: const Text('Choose a destination playlist'),
        actions: [
          ...playlists.map(
            (pl) => CupertinoActionSheetAction(
              onPressed: () async {
                Navigator.pop(ctx);
                await HapticFeedback.lightImpact();
                await ref
                    .read(playlistRepositoryProvider)
                    .addTrackToPlaylist(pl.id, track.id);
              },
              child: Text(pl.name),
            ),
          ),
          CupertinoActionSheetAction(
            isDestructiveAction: false,
            onPressed: () {
              Navigator.pop(ctx);
              HapticFeedback.lightImpact();
              _showCreatePlaylistDialog(context, track, ref);
            },
            child: const Text('New Playlist...'),
          ),
        ],
        cancelButton: CupertinoActionSheetAction(
          isDefaultAction: true,
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Cancel'),
        ),
      ),
    );
  });
}

void _showCreatePlaylistDialog(
  BuildContext context,
  Track track,
  WidgetRef ref,
) {
  final controller = TextEditingController();
  showCupertinoDialog<void>(
    context: context,
    builder: (ctx) => CupertinoAlertDialog(
      title: const Text('New Playlist'),
      content: Padding(
        padding: const EdgeInsets.only(top: 12.0),
        child: CupertinoTextField(
          controller: controller,
          placeholder: 'Playlist Name',
          autofocus: true,
        ),
      ),
      actions: [
        CupertinoDialogAction(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Cancel'),
        ),
        CupertinoDialogAction(
          isDefaultAction: true,
          onPressed: () async {
            final name = controller.text.trim();
            if (name.isNotEmpty) {
              Navigator.pop(ctx);
              await HapticFeedback.lightImpact();
              final createRes = await ref
                  .read(playlistRepositoryProvider)
                  .createPlaylist(name);
              if (createRes.isSuccess) {
                await ref
                    .read(playlistRepositoryProvider)
                    .addTrackToPlaylist(createRes.dataOrNull!, track.id);
              }
            }
          },
          child: const Text('Create'),
        ),
      ],
    ),
  );
}
