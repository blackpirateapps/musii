import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/bootstrap/providers.dart';
import '../../library/domain/entities/music_entities.dart';

Future<bool> showNewPlaylistForm(
  BuildContext context, {
  Track? initialTrack,
  List<Track> initialTracks = const [],
}) async =>
    await showCupertinoSheet<bool>(
      context: context,
      enableDrag: false,
      topGap: 0.14,
      scrollableBuilder: (_, controller) => _NewPlaylistForm(
        initialTrack: initialTrack,
        initialTracks: initialTracks,
        scrollController: controller,
      ),
    ) ??
    false;

class _NewPlaylistForm extends ConsumerStatefulWidget {
  const _NewPlaylistForm({
    required this.initialTrack,
    required this.initialTracks,
    required this.scrollController,
  });

  final Track? initialTrack;
  final List<Track> initialTracks;
  final ScrollController scrollController;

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
    final repository = ref.read(playlistRepositoryProvider);
    final name = _name.text.trim();
    final result = widget.initialTracks.isEmpty
        ? await repository.createPlaylist(
            name,
            initialTrackId: widget.initialTrack?.id,
            syncWithYouTubeMusic: _sync,
          )
        : await repository.createPlaylist(
            name,
            initialTrackIds: widget.initialTracks
                .map((track) => track.id)
                .toList(),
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
        (widget.initialTrack == null ||
            widget.initialTrack?.youtubeVideoId != null) &&
        widget.initialTracks.every((track) => track.youtubeVideoId != null);
    final background = CupertinoColors.systemGroupedBackground.resolveFrom(
      context,
    );
    final hint = !canSyncTrack
        ? 'Only YouTube Music songs can be synced.'
        : account == null
        ? 'Sign in to YouTube Music in Settings to sync playlists.'
        : 'Creates a private playlist in your YouTube Music account.';
    return PopScope(
      canPop: !_saving,
      child: CupertinoPageScaffold(
        backgroundColor: background,
        navigationBar: CupertinoNavigationBar(
          backgroundColor: background,
          middle: const Text('New Playlist'),
          automaticallyImplyLeading: false,
          leading: CupertinoButton(
            minimumSize: const Size.square(44),
            padding: EdgeInsets.zero,
            onPressed: _saving ? null : () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          trailing: CupertinoButton(
            minimumSize: const Size.square(44),
            padding: EdgeInsets.zero,
            onPressed: _canCreate ? _create : null,
            child: _saving
                ? const CupertinoActivityIndicator()
                : const Text(
                    'Create',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
          ),
        ),
        child: SafeArea(
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 540),
              child: ListView(
                controller: widget.scrollController,
                padding: const EdgeInsets.only(top: 12, bottom: 24),
                children: [
                  CupertinoFormSection.insetGrouped(
                    header: const Text('Name'),
                    children: [
                      CupertinoTextFormFieldRow(
                        controller: _name,
                        placeholder: 'Playlist Name',
                        autofocus: true,
                        enabled: !_saving,
                        textInputAction: TextInputAction.done,
                        textCapitalization: TextCapitalization.sentences,
                        onChanged: (_) => setState(() => _error = null),
                        onFieldSubmitted: (_) => _create(),
                      ),
                    ],
                  ),
                  CupertinoFormSection.insetGrouped(
                    footer: Text(hint),
                    children: [
                      MergeSemantics(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 8,
                          ),
                          child: Row(
                            children: [
                              const Expanded(
                                child: Text('Sync with YouTube Music'),
                              ),
                              const SizedBox(width: 12),
                              CupertinoSwitch(
                                value: _sync,
                                onChanged:
                                    _saving ||
                                        (!_sync &&
                                            (!canSyncTrack || account == null))
                                    ? null
                                    : (value) => setState(() {
                                        _sync = value;
                                        _error = null;
                                      }),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (_error case final message?)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: Semantics(
                        liveRegion: true,
                        child: Text(
                          message,
                          style: TextStyle(
                            color: CupertinoColors.destructiveRed.resolveFrom(
                              context,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
