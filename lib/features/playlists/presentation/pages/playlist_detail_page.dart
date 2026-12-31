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
import '../../../playlist_import/presentation/import_widgets.dart';
import '../../../playlist_import/presentation/playlist_import_page.dart';
import '../../../playlist_import/presentation/playlist_import_providers.dart';
import '../../../playlist_import/presentation/unavailable_playlist_section.dart';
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

  Future<void> _showMenu(
    BuildContext context,
    WidgetRef ref,
    Playlist playlist,
  ) async {
    final action = await showCupertinoModalPopup<String>(
      context: context,
      builder: (sheet) => CupertinoActionSheet(
        title: Text(playlist.name),
        actions: [
          CupertinoActionSheetAction(
            onPressed: () => Navigator.pop(sheet, 'rename'),
            child: const Text('Rename'),
          ),
          if (playlist.trackCount > 1 && playlist.youtubePlaylistId == null)
            CupertinoActionSheetAction(
              onPressed: () => Navigator.pop(sheet, 'reorder'),
              child: const Text('Reorder songs'),
            ),
          CupertinoActionSheetAction(
            onPressed: () => Navigator.pop(sheet, 'delete'),
            isDestructiveAction: true,
            child: const Text('Delete Playlist'),
          ),
        ],
        cancelButton: CupertinoActionSheetAction(
          onPressed: () => Navigator.pop(sheet),
          child: const Text('Cancel'),
        ),
      ),
    );
    if (!context.mounted) return;
    if (action == 'delete') {
      _showDeleteConfirm(context, ref, playlist.name);
    } else if (action == 'rename') {
      final name = await showCupertinoDialog<String>(
        context: context,
        builder: (_) => _RenamePlaylistDialog(name: playlist.name),
      );
      if (!context.mounted || name == null) return;
      final result = await ref
          .read(playlistRepositoryProvider)
          .renamePlaylist(playlist.id, name);
      if (!result.isSuccess && context.mounted) {
        await showImportError(context, result.failureOrNull!);
      }
    } else if (action == 'reorder') {
      await Navigator.of(context, rootNavigator: true).push<void>(
        CupertinoPageRoute(
          builder: (_) => _ReorderPlaylistPage(id: playlist.id),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final playlistsAsync = ref.watch(playlistsProvider);
    final tracksAsync = ref.watch(playlistEntriesProvider(playlistId));
    final provenance = ref.watch(importedProvenanceProvider(playlistId)).value;
    final spotify = ref.watch(
      spotifyPlaylistForDestinationProvider(playlistId),
    );
    final driveMembers = provenance == null
        ? null
        : ref.watch(importDriveMembershipProvider).value ?? const <String>{};
    final allUnavailable =
        ref.watch(unavailablePlaylistProvider(playlistId)).value ?? const [];
    final unavailable = allUnavailable
        .where((row) => !row.spotify || spotify != null)
        .toList();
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
        trailing: driveTracksOnly || playlist.id.isEmpty
            ? null
            : CupertinoButton(
                padding: EdgeInsets.zero,
                onPressed: () => _showMenu(context, ref, playlist),
                child: const Icon(
                  CupertinoIcons.ellipsis,
                  semanticLabel: 'Playlist actions',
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
          data: (savedEntries) {
            final allEntries = savedEntries
                .where(
                  (entry) =>
                      entry.track.driveFileId == null ||
                      driveMembers == null ||
                      driveMembers.contains(entry.track.id),
                )
                .toList();
            final driveUnavailable = savedEntries.length - allEntries.length;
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
                          '${tracks.length} ${tracks.length == 1 ? 'song' : 'songs'}'
                          "${unavailable.isEmpty ? '' : ' · ${unavailable.length} unavailable'}",
                          style: TextStyle(
                            fontSize: 15,
                            color: isDark
                                ? CupertinoColors.white.withOpacity(0.6)
                                : CupertinoColors.black.withOpacity(0.6),
                          ),
                        ),
                        const SizedBox(height: 32),

                        if (tracks.isNotEmpty || provenance != null)
                          Row(
                            children: [
                              Expanded(
                                child: ImportButton(
                                  'Play',
                                  primary: true,
                                  onPressed: tracks.isEmpty
                                      ? null
                                      : () => ref
                                            .read(playbackRepositoryProvider)
                                            .playCollection(
                                              tracks,
                                              startIndex: 0,
                                              shuffle: false,
                                            ),
                                ),
                              ),
                              const SizedBox(width: AppSpacing.sm),
                              Expanded(
                                child: ImportButton(
                                  'Shuffle',
                                  onPressed: tracks.isEmpty
                                      ? null
                                      : () => ref
                                            .read(playbackRepositoryProvider)
                                            .playCollection(
                                              tracks,
                                              startIndex: 0,
                                              shuffle: true,
                                            ),
                                ),
                              ),
                            ],
                          ),
                        if (provenance != null)
                          if (spotify != null)
                            CupertinoButton(
                              onPressed: () => openSpotifyAttribution(spotify),
                              child: const Text('Imported from Spotify'),
                            )
                          else
                            Text(
                              provenance.spotifyId == null
                                  ? 'Imported from file'
                                  : 'Imported playlist',
                            ),
                        if (driveUnavailable > 0)
                          Text(
                            '$driveUnavailable songs require the original Google Drive connection.',
                          ),
                        if (allUnavailable.length > unavailable.length)
                          const Text(
                            'Connect the original Spotify account to see its unavailable entries.',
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

                if (tracks.isEmpty &&
                    unavailable.isEmpty &&
                    driveUnavailable == 0 &&
                    allUnavailable.isEmpty)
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

                if (!driveTracksOnly && unavailable.isNotEmpty)
                  UnavailablePlaylistSection(
                    playlistId: playlistId,
                    rows: unavailable,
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

class _RenamePlaylistDialog extends StatefulWidget {
  const _RenamePlaylistDialog({required this.name});
  final String name;

  @override
  State<_RenamePlaylistDialog> createState() => _RenamePlaylistDialogState();
}

class _RenamePlaylistDialogState extends State<_RenamePlaylistDialog> {
  late final _name = TextEditingController(text: widget.name);

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CupertinoAlertDialog(
    title: const Text('Rename playlist'),
    content: Padding(
      padding: const EdgeInsets.only(top: AppSpacing.sm),
      child: CupertinoTextField(
        controller: _name,
        autofocus: true,
        maxLength: 200,
        onChanged: (_) => setState(() {}),
      ),
    ),
    actions: [
      CupertinoDialogAction(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      CupertinoDialogAction(
        onPressed: _name.text.trim().isEmpty
            ? null
            : () => Navigator.pop(context, _name.text.trim()),
        child: const Text('Save'),
      ),
    ],
  );
}

class _ReorderPlaylistPage extends ConsumerStatefulWidget {
  const _ReorderPlaylistPage({required this.id});
  final String id;

  @override
  ConsumerState<_ReorderPlaylistPage> createState() =>
      _ReorderPlaylistPageState();
}

class _ReorderPlaylistPageState extends ConsumerState<_ReorderPlaylistPage> {
  bool _busy = false;

  Future<void> _move(int from, int to) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final result = await ref
          .read(playlistRepositoryProvider)
          .reorderPlaylistTracks(widget.id, from, to);
      if (!result.isSuccess && mounted) {
        await showImportError(context, result.failureOrNull!);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final entries =
        ref.watch(playlistEntriesProvider(widget.id)).value ??
        const <PlaylistEntry>[];
    final imported =
        ref.watch(importedProvenanceProvider(widget.id)).value != null;
    final driveMembers = imported
        ? ref.watch(importDriveMembershipProvider).value ?? const <String>{}
        : null;
    return ImportFrame(
      title: 'Reorder songs',
      body: ReorderableList(
        itemCount: entries.length,
        onReorderItem: _move,
        itemBuilder: (context, index) {
          final entry = entries[index];
          return ImportTile(
            key: ValueKey(entry.id),
            title:
                entry.track.driveFileId != null &&
                    driveMembers?.contains(entry.track.id) == false
                ? 'Unavailable Drive song'
                : entry.track.title,
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                CupertinoButton(
                  padding: EdgeInsets.zero,
                  onPressed: _busy || index == 0
                      ? null
                      : () => _move(index, index - 1),
                  child: const Icon(
                    CupertinoIcons.chevron_up,
                    size: 18,
                    semanticLabel: 'Move earlier',
                  ),
                ),
                CupertinoButton(
                  padding: EdgeInsets.zero,
                  onPressed: _busy || index == entries.length - 1
                      ? null
                      : () => _move(index, index + 1),
                  child: const Icon(
                    CupertinoIcons.chevron_down,
                    size: 18,
                    semanticLabel: 'Move later',
                  ),
                ),
                ReorderableDragStartListener(
                  index: index,
                  enabled: !_busy,
                  child: const Padding(
                    padding: EdgeInsets.all(AppSpacing.sm),
                    child: Icon(CupertinoIcons.line_horizontal_3),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
