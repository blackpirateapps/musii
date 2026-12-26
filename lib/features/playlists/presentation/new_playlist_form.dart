import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/bootstrap/providers.dart';
import '../../library/domain/entities/music_entities.dart';

Future<bool> showNewPlaylistForm(
  BuildContext context, {
  Track? initialTrack,
}) async =>
    await showCupertinoDialog<bool>(
      context: context,
      builder: (_) => _NewPlaylistForm(initialTrack: initialTrack),
    ) ??
    false;

class _NewPlaylistForm extends ConsumerStatefulWidget {
  const _NewPlaylistForm({this.initialTrack});

  final Track? initialTrack;

  @override
  ConsumerState<_NewPlaylistForm> createState() => _NewPlaylistFormState();
}

class _NewPlaylistFormState extends ConsumerState<_NewPlaylistForm> {
  final _name = TextEditingController();
  bool _sync = false;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  bool get _canCreate =>
      !_saving &&
      _name.text.trim().isNotEmpty &&
      (!_sync || ref.read(activeYouTubeMusicAccountProvider) != null);

  Future<void> _create() async {
    if (!_canCreate) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    final result = await ref
        .read(playlistRepositoryProvider)
        .createPlaylist(
          _name.text.trim(),
          initialTrackId: widget.initialTrack?.id,
          syncWithYouTubeMusic: _sync,
        );
    if (!mounted) return;
    if (result.isSuccess) {
      Navigator.pop(context, true);
      return;
    }
    setState(() {
      _saving = false;
      _error = result.failureOrNull!.message;
    });
  }

  @override
  Widget build(BuildContext context) {
    final account = ref.watch(activeYouTubeMusicAccountProvider);
    final canSyncTrack =
        widget.initialTrack == null ||
        widget.initialTrack?.youtubeVideoId != null;
    return PopScope(
      canPop: !_saving,
      child: CupertinoAlertDialog(
        title: const Text('New Playlist'),
        content: Column(
          children: [
            const SizedBox(height: 12),
            CupertinoTextField(
              controller: _name,
              placeholder: 'Playlist Name',
              autofocus: true,
              enabled: !_saving,
              textInputAction: TextInputAction.done,
              onChanged: (_) => setState(() => _error = null),
              onSubmitted: (_) => _create(),
            ),
            const SizedBox(height: 12),
            CupertinoListTile(
              padding: EdgeInsets.zero,
              title: const Text('Sync with YouTube Music', maxLines: 3),
              trailing: CupertinoSwitch(
                value: _sync,
                onChanged:
                    _saving || (!_sync && (!canSyncTrack || account == null))
                    ? null
                    : (value) => setState(() {
                        _sync = value;
                        _error = null;
                      }),
              ),
            ),
            Text(
              !canSyncTrack
                  ? 'Only YouTube Music songs can be synced.'
                  : account == null
                  ? 'Sign in to YouTube Music in Settings to sync playlists.'
                  : 'Create a private playlist in your YouTube Music account.',
            ),
            if (_error case final message?)
              Semantics(liveRegion: true, child: Text(message)),
          ],
        ),
        actions: [
          CupertinoDialogAction(
            onPressed: _saving ? null : () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          CupertinoDialogAction(
            isDefaultAction: true,
            onPressed: _canCreate ? _create : null,
            child: _saving
                ? const CupertinoActivityIndicator()
                : const Text('Create'),
          ),
        ],
      ),
    );
  }
}
