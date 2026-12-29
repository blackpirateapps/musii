part of 'track_overflow_sheet.dart';

class _PlaylistChoices extends ConsumerStatefulWidget {
  const _PlaylistChoices({required this.tracks, required this.onAdded});

  final List<Track> tracks;
  final VoidCallback onAdded;

  @override
  ConsumerState<_PlaylistChoices> createState() => _PlaylistChoicesState();
}

class _PlaylistChoicesState extends ConsumerState<_PlaylistChoices> {
  bool _saving = false;

  Future<void> _save(Future<AppFailure?> Function() action) async {
    if (_saving) return;
    setState(() => _saving = true);
    unawaited(HapticFeedback.lightImpact());
    final failure = await action();
    if (!mounted) return;
    setState(() => _saving = false);
    if (failure == null) {
      widget.onAdded();
    } else {
      await _showError(context, 'Could Not Add to Playlist', failure.message);
    }
  }

  Future<void> _newPlaylist() async {
    final created = await showNewPlaylistForm(
      context,
      initialTrack: widget.tracks.length == 1 ? widget.tracks.single : null,
      initialTracks: widget.tracks.length > 1 ? widget.tracks : const [],
    );
    if (created && mounted) widget.onAdded();
  }

  Future<void> _addTo(Playlist playlist) async {
    final repository = ref.read(playlistRepositoryProvider);
    await _save(() async {
      final ids = widget.tracks.map((track) => track.id).toList();
      final result = ids.length == 1
          ? await repository.addTrackToPlaylist(playlist.id, ids.single)
          : await repository.addTracksToPlaylist(playlist.id, ids);
      return result.failureOrNull;
    });
  }

  @override
  Widget build(BuildContext context) {
    final playlists = ref.watch(playlistsProvider);
    return SliverMainAxisGroup(
      slivers: [
        SliverToBoxAdapter(
          child: Column(
            children: [
              const SizedBox(height: 9),
              if (widget.tracks.length == 1)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: _TrackHeader(track: widget.tracks.single),
                )
              else
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text('${widget.tracks.length} songs selected'),
                ),
              const SizedBox(height: 3),
              _SheetRow(
                title: 'New Playlist',
                largeLeading: true,
                minimumHeight: 57,
                leading: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(9),
                    color: const Color(0x3AEE3B64),
                  ),
                  child: const Icon(
                    CupertinoIcons.plus,
                    color: _accent,
                    size: 23,
                  ),
                ),
                onPressed: _saving ? null : _newPlaylist,
              ),
            ],
          ),
        ),
        playlists.when(
          loading: () => const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.all(14),
              child: Center(
                child: CupertinoActivityIndicator(color: _secondary),
              ),
            ),
          ),
          error: (_, _) => SliverToBoxAdapter(
            child: _SheetRow(
              title: 'Could not load playlists',
              subtitle: 'Tap to retry',
              leading: const Icon(CupertinoIcons.refresh),
              onPressed: () => ref.invalidate(playlistsProvider),
            ),
          ),
          data: (playlists) => SliverList.builder(
            itemCount: playlists.length,
            itemBuilder: (_, index) {
              final playlist = playlists[index];
              return Column(
                children: [
                  const _SheetDivider(inset: 5),
                  _SheetRow(
                    title: playlist.name,
                    subtitle:
                        '${playlist.trackCount} ${playlist.trackCount == 1 ? 'song' : 'songs'}',
                    largeLeading: true,
                    leading: _PlaylistThumbnail(playlist: playlist),
                    onPressed: _saving ? null : () => _addTo(playlist),
                  ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}

class _PlaylistThumbnail extends ConsumerWidget {
  const _PlaylistThumbnail({required this.playlist});

  final Playlist playlist;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final path = playlist.artworkPath;
    final tracks = (path == null || path.isEmpty) && playlist.trackCount > 0
        ? ref.watch(playlistTracksProvider(playlist.id)).value
        : null;
    final cover = tracks
        ?.where(
          (track) =>
              (track.artworkPath?.isNotEmpty ?? false) ||
              (track.artworkUrl?.isNotEmpty ?? false),
        )
        .firstOrNull;
    return AlbumArtwork(
      artworkPath: path?.isNotEmpty == true ? path : cover?.artworkPath,
      artworkUrl: cover?.artworkUrl,
      title: playlist.name,
      size: 46,
      borderRadius: 9,
    );
  }
}

Future<void> _showError(BuildContext context, String title, String message) =>
    showCupertinoDialog<void>(
      context: context,
      builder: (context) => CupertinoAlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          CupertinoDialogAction(
            onPressed: () => Navigator.pop(context),
            child: const Text('OK'),
          ),
        ],
      ),
    );
