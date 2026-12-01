part of 'track_overflow_sheet.dart';

class _PlaylistChoices extends ConsumerStatefulWidget {
  const _PlaylistChoices({required this.track, required this.onAdded});

  final Track track;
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
    final name = await showCupertinoDialog<String>(
      context: context,
      builder: (_) => const _PlaylistNameDialog(),
    );
    if (name == null || !mounted) return;
    final repository = ref.read(playlistRepositoryProvider);
    await _save(() async {
      final result = await repository.createPlaylist(
        name,
        initialTrackId: widget.track.id,
      );
      return result.failureOrNull;
    });
  }

  Future<void> _addTo(Playlist playlist) async {
    final repository = ref.read(playlistRepositoryProvider);
    await _save(() async {
      final result = await repository.addTrackToPlaylist(
        playlist.id,
        widget.track.id,
      );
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
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: _TrackHeader(track: widget.track),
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

class _PlaylistNameDialog extends StatefulWidget {
  const _PlaylistNameDialog();

  @override
  State<_PlaylistNameDialog> createState() => _PlaylistNameDialogState();
}

class _PlaylistNameDialogState extends State<_PlaylistNameDialog> {
  final _name = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _name.text.trim();
    if (name.isNotEmpty) Navigator.pop(context, name);
  }

  @override
  Widget build(BuildContext context) {
    return CupertinoAlertDialog(
      title: const Text('New Playlist'),
      content: Padding(
        padding: const EdgeInsets.only(top: 12),
        child: CupertinoTextField(
          controller: _name,
          placeholder: 'Playlist Name',
          autofocus: true,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _submit(),
        ),
      ),
      actions: [
        CupertinoDialogAction(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        CupertinoDialogAction(
          isDefaultAction: true,
          onPressed: _submit,
          child: const Text('Create'),
        ),
      ],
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
