import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/database/app_database.dart';
import '../data/playlist_import_coordinator.dart';
import 'import_match_page.dart';
import 'import_widgets.dart';
import 'playlist_import_providers.dart';
import 'playlist_import_page.dart';

class UnavailablePlaylistSection extends ConsumerStatefulWidget {
  const UnavailablePlaylistSection({
    super.key,
    required this.playlistId,
    required this.rows,
  });
  final String playlistId;
  final List<UnavailablePlaylistRow> rows;

  @override
  ConsumerState<UnavailablePlaylistSection> createState() =>
      _UnavailablePlaylistSectionState();
}

class _UnavailablePlaylistSectionState
    extends ConsumerState<UnavailablePlaylistSection> {
  bool _expanded = false;
  bool _retrying = false;
  String? _progress;
  PlaylistImportCoordinator? _coordinator;

  @override
  void dispose() {
    if (_retrying) _coordinator?.cancelRepair(widget.playlistId);
    super.dispose();
  }

  Future<void> _retry() async {
    if (_retrying) return;
    final coordinator = ref.read(playlistImportProvider);
    _coordinator = coordinator;
    setState(() => _retrying = true);
    try {
      await coordinator.retryUnavailable(
        widget.playlistId,
        onProgress: (checked, total) {
          if (mounted) {
            setState(
              () => _progress = 'Checked $checked of $total unavailable songs',
            );
          }
        },
      );
    } catch (error) {
      if (mounted) await showImportError(context, error);
    } finally {
      if (mounted) setState(() => _retrying = false);
    }
  }

  Future<void> _remove(UnavailablePlaylistRow row) async {
    final confirm = await confirmImportAction(
      context,
      'Remove unavailable song?',
      'Remove ${row.metadata.title} from this playlist.',
      'Remove',
      destructive: true,
    );
    if (!mounted || !confirm) return;
    try {
      await ref.read(playlistImportProvider).removeUnavailable(row);
    } catch (error) {
      if (mounted) await showImportError(context, error);
    }
  }

  @override
  Widget build(BuildContext context) => SliverMainAxisGroup(
    slivers: [
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                expanded: _expanded,
                child: ImportTile(
                  title: 'Unavailable songs (${widget.rows.length})',
                  icon: _expanded
                      ? CupertinoIcons.chevron_down
                      : CupertinoIcons.chevron_right,
                  onTap: () => setState(() => _expanded = !_expanded),
                ),
              ),
              if (_expanded &&
                  widget.rows.any((row) => row.metadata.unsupported == null))
                ImportButton(
                  _retrying ? 'Cancel retry' : 'Retry unmatched songs',
                  onPressed: _retrying
                      ? () => _coordinator?.cancelRepair(widget.playlistId)
                      : _retry,
                ),
              if (_expanded && _progress != null)
                Semantics(liveRegion: true, child: Text(_progress!)),
            ],
          ),
        ),
      ),
      if (_expanded)
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          sliver: SliverList.builder(
            itemCount: widget.rows.length,
            itemBuilder: (context, index) {
              final row = widget.rows[index];
              final song = row.metadata;
              return ImportTile(
                title: song.title,
                subtitle: [
                  song.artists,
                  importDurationLabel(song.durationMs),
                  row.reason,
                ].where((part) => part.isNotEmpty).join(' · '),
                icon: CupertinoIcons.exclamationmark_circle,
                iconColor: CupertinoColors.secondaryLabel.resolveFrom(context),
                trailing: CupertinoButton(
                  padding: EdgeInsets.zero,
                  onPressed: () async {
                    final action = await showCupertinoModalPopup<String>(
                      context: context,
                      builder: (sheet) => CupertinoActionSheet(
                        title: Text(song.title),
                        actions: [
                          CupertinoActionSheetAction(
                            onPressed: () => Navigator.pop(sheet, 'replace'),
                            child: const Text('Find replacement'),
                          ),
                          CupertinoActionSheetAction(
                            isDestructiveAction: true,
                            onPressed: () => Navigator.pop(sheet, 'remove'),
                            child: const Text('Remove unavailable song'),
                          ),
                        ],
                        cancelButton: CupertinoActionSheetAction(
                          onPressed: () => Navigator.pop(sheet),
                          child: const Text('Cancel'),
                        ),
                      ),
                    );
                    if (!mounted || !context.mounted) return;
                    if (action == 'remove') {
                      await _remove(row);
                    } else if (action == 'replace') {
                      final attribution = ref.read(
                        spotifyPlaylistForDestinationProvider(row.playlistId),
                      );
                      final coordinator = ref.read(playlistImportProvider);
                      await Navigator.of(
                        context,
                        rootNavigator: true,
                      ).push<bool>(
                        CupertinoPageRoute(
                          builder: (_) => ImportMatchPage(
                            song: song,
                            suggestions: const [],
                            attribution: row.spotify && attribution != null
                                ? CupertinoButton(
                                    onPressed: () =>
                                        openSpotifyAttribution(attribution),
                                    child: const Text('Open in Spotify'),
                                  )
                                : null,
                            onConfirm: (track) =>
                                coordinator.replace(row, track),
                          ),
                        ),
                      );
                    }
                  },
                  child: const Icon(
                    CupertinoIcons.ellipsis,
                    semanticLabel: 'Unavailable song actions',
                  ),
                ),
              );
            },
          ),
        ),
    ],
  );
}
