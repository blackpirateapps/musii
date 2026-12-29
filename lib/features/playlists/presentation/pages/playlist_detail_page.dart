import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/bootstrap/providers.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../cache/presentation/collection_download_button.dart';
import '../../../cache/presentation/collection_downloads.dart';
import '../../../library/presentation/widgets/empty_state.dart';
import '../../../library/presentation/widgets/playlist_card.dart';
import '../../../library/presentation/widgets/song_row.dart';
import '../../../library/presentation/widgets/track_overflow_sheet.dart';
import '../../../playback/presentation/widgets/collection_queue_button.dart';
import '../../domain/entities/playlist_entities.dart';
import '../../../library/presentation/widgets/track_selection.dart';

class PlaylistDetailPage extends ConsumerWidget {
  final String playlistId;

  final bool driveTracksOnly;

  const PlaylistDetailPage({
    super.key,
    required this.playlistId,
    this.driveTracksOnly = false,
  });

  void _showDeleteConfirm(BuildContext context, WidgetRef ref, String name) {
    showCupertinoDialog(
      context: context,
      builder: (ctx) => CupertinoAlertDialog(
        title: Text('Delete "$name"?'),
        content: const Text(
          'Are you sure you want to delete this playlist? Tracks will remain in your library.',
        ),
        actions: [
          CupertinoDialogAction(
            child: const Text('Cancel'),
            onPressed: () => Navigator.pop(ctx),
          ),
          CupertinoDialogAction(
            isDestructiveAction: true,
            child: const Text('Delete'),
            onPressed: () async {
              Navigator.pop(ctx);
              await ref
                  .read(playlistRepositoryProvider)
                  .deletePlaylist(playlistId);
              if (context.mounted) {
                Navigator.pop(context);
              }
            },
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final playlistsAsync = ref.watch(playlistsProvider);
    final tracksAsync = ref.watch(playlistEntriesProvider(playlistId));
    final currentTrackId = ref.watch(
      playerStateProvider.select((s) => s.value?.currentTrack?.id),
    );
    final isDark = CupertinoTheme.brightnessOf(context) == Brightness.dark;

    final playlists = playlistsAsync.value ?? <Playlist>[];
    final playlist =
        playlists.where((p) => p.id == playlistId).firstOrNull ??
        Playlist(
          id: '',
          name: 'Playlist',
          createdAt: DateTime.fromMillisecondsSinceEpoch(0),
          updatedAt: DateTime.fromMillisecondsSinceEpoch(0),
        );

    return CupertinoPageScaffold(
      backgroundColor: isDark
          ? CupertinoColors.black
          : CupertinoColors.systemBackground,
      navigationBar: CupertinoNavigationBar(
        previousPageTitle: 'Library',
        backgroundColor: CupertinoColors.transparent,
        border: null,
        trailing: driveTracksOnly
            ? null
            : CupertinoButton(
                padding: EdgeInsets.zero,
                minSize: 0,
                onPressed: () {
                  if (playlist.id.isNotEmpty) {
                    _showDeleteConfirm(context, ref, playlist.name);
                  }
                },
                child: Icon(
                  CupertinoIcons.trash,
                  color: isDark
                      ? CupertinoColors.white.withOpacity(0.5)
                      : CupertinoColors.black.withOpacity(0.5),
                  size: 22,
                ),
              ),
      ),
      child: SafeArea(
        bottom: false,
        child: tracksAsync.when(
          loading: () =>
              const Center(child: CupertinoActivityIndicator(radius: 14)),
          error: (e, _) => EmptyState(
            icon: CupertinoIcons.exclamationmark_triangle,
            title: 'Error loading playlist',
            subtitle: e.toString(),
          ),
          data: (allEntries) {
            final entries = driveTracksOnly
                ? allEntries
                      .where((entry) => entry.track.driveFileId != null)
                      .toList()
                : allEntries;
            final tracks = entries.map((entry) => entry.track).toList();
            final artworkSize = MediaQuery.of(context).size.width * 0.50;

            return CustomScrollView(
              physics: const BouncingScrollPhysics(),
              slivers: [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                      vertical: AppSpacing.lg,
                    ),
                    child: Column(
                      children: [
                        Center(
                          child: Container(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(16.0),
                              boxShadow: [
                                BoxShadow(
                                  color: CupertinoColors.black.withOpacity(
                                    isDark ? 0.4 : 0.15,
                                  ),
                                  blurRadius: 24,
                                  offset: const Offset(0, 12),
                                ),
                              ],
                            ),
                            child: PlaylistArtwork(
                              playlist: playlist,
                              tracks: tracks,
                              size: artworkSize,
                            ),
                          ),
                        ),
                        const SizedBox(height: 32),
                        Text(
                          playlist.name,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.5,
                            color: isDark
                                ? CupertinoColors.white
                                : CupertinoColors.black,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '${tracks.length} ${tracks.length == 1 ? 'song' : 'songs'}',
                          style: TextStyle(
                            fontSize: 15,
                            color: isDark
                                ? CupertinoColors.white.withOpacity(0.6)
                                : CupertinoColors.black.withOpacity(0.6),
                          ),
                        ),
                        const SizedBox(height: 32),

                        // Play
                        if (tracks.isNotEmpty)
                          Row(
                            children: [
                              Expanded(
                                child: CupertinoButton(
                                  color: CupertinoColors.systemPink,
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 14,
                                  ),
                                  borderRadius: BorderRadius.circular(100),
                                  onPressed: () => ref
                                      .read(playbackRepositoryProvider)
                                      .playTrack(tracks.first, queue: tracks),
                                  child: const Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(
                                        CupertinoIcons.play_fill,
                                        size: 20,
                                        color: CupertinoColors.white,
                                      ),
                                      SizedBox(width: 8),
                                      Text(
                                        'Play',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 16,
                                          color: CupertinoColors.white,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        if (tracks.isNotEmpty)
                          CollectionQueueButton(tracks: tracks),
                        if (playlist.id.isNotEmpty && allEntries.isNotEmpty)
                          CollectionDownloadButton(
                            collection: DownloadCollection(
                              id: 'playlist:local:${playlist.id}',
                              title: playlist.name,
                              artworkPath:
                                  playlist.artworkPath ??
                                  allEntries.first.track.artworkPath,
                              artworkUrl: allEntries.first.track.artworkUrl,
                            ),
                            visibleTracks: tracks,
                            loadTracks: () async => [
                              for (final entry in allEntries) entry.track,
                            ],
                          ),
                        const SizedBox(height: AppSpacing.md),
                      ],
                    ),
                  ),
                ),

                if (tracks.isEmpty)
                  const SliverFillRemaining(
                    child: EmptyState(
                      icon: CupertinoIcons.music_note_list,
                      title: 'Playlist is Empty',
                      subtitle: 'Add songs to this playlist from any track overflow menu.',
                    ),
                  )
                else
                  SliverList(
                    delegate: SliverChildBuilderDelegate((context, index) {
                      final track = tracks[index];
                      final isPlaying = currentTrackId == track.id;
                      return SongRow(
                        track: track,
                        selectionOccurrence: entries[index].id,
                        isPlaying: isPlaying,
                        trackNumber: index + 1,
                        onTap: () => ref
                            .read(playbackRepositoryProvider)
                            .playTrack(track, queue: tracks, queueIndex: index),
                        onMore: () => showTrackActionSheet(
                          context: context,
                          track: track,
                          ref: ref,
                          trackContext: TrackActionContext.playlist,
                          onRemoveFromPlaylist: () async {
                            final result = await ref
                                .read(playlistRepositoryProvider)
                                .removePlaylistEntry(
                                  playlistId,
                                  entries[index].id,
                                );
                            if (result.isSuccess || !context.mounted) return;
                            await showCupertinoDialog<void>(
                              context: context,
                              builder: (dialogContext) => CupertinoAlertDialog(
                                title: const Text('Could Not Remove Song'),
                                content: Text(result.failureOrNull!.message),
                                actions: [
                                  CupertinoDialogAction(
                                    onPressed: () =>
                                        Navigator.pop(dialogContext),
                                    child: const Text('OK'),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      );
                    }, childCount: tracks.length),
                  ),

                const SliverToBoxAdapter(child: SizedBox(height: 120)),
              ],
            ).withTrackSelection(scopeId: playlistId);
          },
        ),
      ),
    );
  }
}
