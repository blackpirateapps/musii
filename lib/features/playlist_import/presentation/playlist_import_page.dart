import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/constants/app_constants.dart';
import '../data/playlist_import_coordinator.dart';
import '../data/spotify_playlist_source.dart';
import '../domain/playlist_import.dart';
import 'import_job_page.dart';
import 'import_widgets.dart';
import 'playlist_import_providers.dart';

enum PlaylistAddAction { create, import }

Future<PlaylistAddAction?> showAddPlaylistSheet(BuildContext context) =>
    showCupertinoModalPopup<PlaylistAddAction>(
      context: context,
      semanticsDismissible: true,
      builder: (sheet) => _AddPlaylistSheet(),
    );

class _AddPlaylistSheet extends StatelessWidget {
  @override
  Widget build(BuildContext context) => GestureDetector(
    onVerticalDragEnd: (details) {
      if ((details.primaryVelocity ?? 0) > 150) Navigator.pop(context);
    },
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: CupertinoTheme.of(context).scaffoldBackgroundColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.all(AppSpacing.md),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: CupertinoColors.systemGrey.resolveFrom(context),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const ImportLabel('Add Playlist'),
              ImportGroup(
                children: [
                  ImportTile(
                    title: 'New Playlist',
                    subtitle: 'Create a playlist in Musii.',
                    icon: CupertinoIcons.plus,
                    onTap: () =>
                        Navigator.pop(context, PlaylistAddAction.create),
                  ),
                  ImportTile(
                    title: 'Import Playlist',
                    subtitle: 'Bring a playlist to Musii.',
                    icon: CupertinoIcons.arrow_down_to_line,
                    onTap: () =>
                        Navigator.pop(context, PlaylistAddAction.import),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              ImportButton('Cancel', onPressed: () => Navigator.pop(context)),
            ],
          ),
        ),
      ),
    ),
  );
}

const _importRoot = 'playlist-import';

Future<String?> showPlaylistImport(BuildContext context) =>
    Navigator.of(context, rootNavigator: true).push<String>(
      CupertinoPageRoute(
        settings: const RouteSettings(name: _importRoot),
        builder: (_) => const PlaylistImportPage(),
      ),
    );

void importAnother(BuildContext context) => Navigator.of(context)
    .popUntil((route) => route.settings.name == _importRoot || route.isFirst);

void openImportedPlaylist(BuildContext context, String id) {
  final navigator = Navigator.of(context);
  navigator.popUntil(
    (route) => route.settings.name == _importRoot || route.isFirst,
  );
  if (navigator.canPop()) navigator.pop(id);
}

Future<T?> pushImportPage<T>(BuildContext context, Widget child) =>
    Navigator.of(context).push<T>(CupertinoPageRoute(builder: (_) => child));

class PlaylistImportPage extends ConsumerStatefulWidget {
  const PlaylistImportPage({super.key});

  @override
  ConsumerState<PlaylistImportPage> createState() => _PlaylistImportPageState();
}

class _PlaylistImportPageState extends ConsumerState<PlaylistImportPage> {
  bool _picking = false;

  Future<void> _pickFile() async {
    if (_picking) return;
    setState(() => _picking = true);
    try {
      final file = await ref.read(playlistFilePickerProvider)();
      if (file == null || !mounted) return;
      final snapshots = await ref.read(playlistFileSourceProvider).read(file);
      if (mounted) {
        await pushImportPage<void>(
          context,
          _PlaylistPreview(snapshots: snapshots),
        );
      }
    } catch (error) {
      if (mounted) await showImportError(context, error);
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final spotify = ref.watch(spotifyPlaylistSourceProvider);
    final owner = ref.watch(spotifyImportOwnerProvider);
    final jobs = ref.watch(importJobsProvider);
    final active =
        jobs.value
            ?.where(
              (job) =>
                  job.phase != ImportState.completed &&
                  (job.sourceAccount == null || job.sourceAccount == owner),
            )
            .toList() ??
        [];
    final lockedSpotify = spotify.available && owner == null
        ? jobs.value
              ?.where(
                (job) =>
                    job.sourceAccount != null &&
                    job.phase != ImportState.completed,
              )
              .firstOrNull
        : null;
    final completed =
        jobs.value
            ?.where(
              (job) =>
                  job.phase == ImportState.completed &&
                  job.playlistId != null &&
                  (job.sourceAccount == null || job.sourceAccount == owner),
            )
            .take(5)
            .toList() ??
        [];
    return ImportFrame(
      title: 'Import Playlist',
      body: ListView(
        children: [
          Text(
            'Bring your playlists to Musii.',
            style: TextStyle(
              color: CupertinoColors.secondaryLabel.resolveFrom(context),
              fontSize: 17,
            ),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: AppSpacing.lg),
            child: Center(child: ImportCover(size: 100)),
          ),
          ImportGroup(
            children: [
              ImportTile(
                title: 'Paste Spotify Link',
                subtitle: spotify.available
                    ? 'Use a link to your own playlist.'
                    : 'Unavailable in this build. Use a Spotify export file.',
                icon: CupertinoIcons.link,
                onTap: spotify.available
                    ? () => pushImportPage<void>(
                        context,
                        _SpotifyLinkPage(fileFallback: _pickFile),
                      )
                    : null,
              ),
              ImportTile(
                title: owner == null ? 'Connect Spotify' : 'Spotify Playlists',
                subtitle: spotify.available
                    ? owner == null
                          ? 'Sign in to select your playlists.'
                          : 'Choose from your connected account.'
                    : 'Spotify account import requires a configured Spotify app.',
                icon: CupertinoIcons.person_crop_circle,
                onTap: spotify.available
                    ? () => pushImportPage<void>(
                        context,
                        _SpotifyAccountPage(fileFallback: _pickFile),
                      )
                    : null,
              ),
              ImportTile(
                title: 'Import from File',
                subtitle: 'Spotify JSON, CSV, M3U or M3U8.',
                icon: CupertinoIcons.doc,
                trailing: _picking ? const CupertinoActivityIndicator() : null,
                onTap: _picking ? null : _pickFile,
              ),
            ],
          ),
          if (jobs.hasError) ...[
            const SizedBox(height: AppSpacing.md),
            const Text('Saved imports could not be loaded.'),
            ImportButton(
              'Retry',
              onPressed: () => ref.invalidate(importJobsProvider),
            ),
          ],
          if (active.isNotEmpty || lockedSpotify != null) ...[
            const ImportLabel('Continue importing'),
            ImportGroup(
              children: [
                if (lockedSpotify != null)
                  ImportTile(
                    title: 'Resume Spotify import',
                    subtitle: 'Reconnect the account that owns the playlist.',
                    icon: CupertinoIcons.clock,
                    onTap: () => pushImportPage<void>(
                      context,
                      ImportJobPage(id: lockedSpotify.id),
                    ),
                  ),
                for (final job in active)
                  ImportTile(
                    title: job.name,
                    subtitle: switch (job.phase) {
                      ImportState.settings => 'Import settings',
                      ImportState.paused => 'Resume import',
                      ImportState.review => 'Review import',
                      _ => 'Open import progress',
                    },
                    icon: CupertinoIcons.clock,
                    onTap: () => pushImportPage<void>(
                      context,
                      ImportJobPage(id: job.id),
                    ),
                  ),
              ],
            ),
          ],
          if (completed.isNotEmpty) ...[
            const ImportLabel('Recent imports'),
            ImportGroup(
              children: [
                for (final job in completed)
                  ImportTile(
                    title: job.name,
                    subtitle: '${job.added} songs added',
                    icon: CupertinoIcons.check_mark_circled,
                    onTap: () => pushImportPage<void>(
                      context,
                      ImportJobPage(id: job.id),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _PlaylistPreview extends ConsumerStatefulWidget {
  const _PlaylistPreview({required this.snapshots});
  final List<ImportSnapshot> snapshots;

  @override
  ConsumerState<_PlaylistPreview> createState() => _PlaylistPreviewState();
}

class _PlaylistPreviewState extends ConsumerState<_PlaylistPreview> {
  late final Set<String> _selected = {
    if (widget.snapshots.length == 1) widget.snapshots.single.key,
  };
  bool _busy = false;

  Future<void> _continue() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final snapshots = widget.snapshots
          .where((item) => _selected.contains(item.key))
          .toList();
      await _continueWithSnapshots(context, ref, snapshots);
    } catch (error) {
      if (mounted) await showImportError(context, error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => ImportFrame(
    title: widget.snapshots.length == 1
        ? 'Playlist preview'
        : 'Select playlists',
    body: ListView(
      children: [
        if (widget.snapshots.length == 1)
          importPreview(
            widget.snapshots.single.name,
            widget.snapshots.single.songs.length,
            source: widget.snapshots.single.spotifyId == null
                ? 'File'
                : 'Spotify',
          )
        else
          ImportGroup(
            children: [
              for (final snapshot in widget.snapshots)
                _selectionTile(
                  context,
                  snapshot.name,
                  '${snapshot.songs.length} songs',
                  _selected.contains(snapshot.key),
                  () => setState(() {
                    if (!_selected.add(snapshot.key)) {
                      _selected.remove(snapshot.key);
                    }
                  }),
                ),
            ],
          ),
        const SizedBox(height: AppSpacing.md),
        Text(
          widget.snapshots.length > 1
              ? '${_selected.length} selected. Each playlist has its own settings and review.'
              : 'Only playlist metadata is read. CSV supports title, artist, album, duration_ms and ISRC. M3U uses EXTINF metadata.',
          style: TextStyle(
            color: CupertinoColors.secondaryLabel.resolveFrom(context),
            fontSize: 14,
          ),
        ),
      ],
    ),
    actions: [
      ImportButton(
        'Continue',
        primary: true,
        busy: _busy,
        onPressed: _selected.isEmpty ? null : _continue,
      ),
    ],
  );
}

Widget _selectionTile(
  BuildContext context,
  String name,
  String? subtitle,
  bool selected,
  VoidCallback onTap,
) => Semantics(
  selected: selected,
  child: ImportTile(
    title: name,
    subtitle: subtitle,
    icon: CupertinoIcons.music_note_list,
    trailing: Icon(
      selected
          ? CupertinoIcons.check_mark_circled_solid
          : CupertinoIcons.circle,
      color: importAccent(context),
    ),
    onTap: onTap,
  ),
);

Future<void> _continueWithSnapshots(
  BuildContext context,
  WidgetRef ref,
  List<ImportSnapshot> snapshots,
) async {
  final coordinator = ref.read(playlistImportProvider);
  final ids = <String>[];
  for (final snapshot in snapshots) {
    final previous = await coordinator.previous(snapshot.key);
    if (!context.mounted) return;
    if (previous?.playlistId case final id?) {
      final choice = await showCupertinoDialog<String>(
        context: context,
        builder: (dialog) => CupertinoAlertDialog(
          title: const Text('Already imported'),
          content: Text('You already imported ${snapshot.name}.'),
          actions: [
            CupertinoDialogAction(
              onPressed: () => Navigator.pop(dialog, 'open'),
              child: const Text('Open Existing'),
            ),
            CupertinoDialogAction(
              onPressed: () => Navigator.pop(dialog, 'copy'),
              child: const Text('Import Another Copy'),
            ),
            CupertinoDialogAction(
              onPressed: () => Navigator.pop(dialog),
              child: const Text('Cancel'),
            ),
          ],
        ),
      );
      if (!context.mounted) return;
      if (choice == 'open') {
        openImportedPlaylist(context, id);
        return;
      }
      if (choice != 'copy') continue;
      ids.addAll(await coordinator.createDrafts([snapshot], anotherCopy: true));
    } else {
      ids.addAll(await coordinator.createDrafts([snapshot]));
    }
  }
  if (ids.isEmpty || !context.mounted) return;
  if (ids.length == 1) {
    await pushImportPage<void>(context, ImportJobPage(id: ids.single));
  } else {
    await pushImportPage<void>(context, _BatchPage(ids: ids));
  }
}

class _BatchPage extends ConsumerWidget {
  const _BatchPage({required this.ids});
  final List<String> ids;

  @override
  Widget build(BuildContext context, WidgetRef ref) => ImportFrame(
    title: 'Selected playlists',
    body: ListView(
      children: [
        ImportGroup(
          children: [
            for (final id in ids)
              Consumer(
                builder: (context, ref, _) {
                  final job = ref.watch(importJobProvider(id)).value;
                  if (job == null) return const SizedBox.shrink();
                  final entries = ref.watch(importEntriesProvider(id)).value;
                  return ImportTile(
                    title: job.name,
                    subtitle: job.phase == ImportState.completed
                        ? 'Imported · ${job.added} songs'
                        : '${entries?.length ?? 0} songs · ${job.phase == ImportState.settings ? 'Settings' : 'Open import'}',
                    icon: CupertinoIcons.music_note_list,
                    onTap: () =>
                        pushImportPage<void>(context, ImportJobPage(id: id)),
                  );
                },
              ),
          ],
        ),
      ],
    ),
  );
}

Future<bool> _connect(BuildContext context, WidgetRef ref) async {
  final source = ref.read(spotifyPlaylistSourceProvider);
  if (source.owner != null) return true;
  final accepted = await confirmImportAction(
    context,
    'Connect Spotify',
    'Allow Musii to read playlists you own for this transfer. Sign in in your browser and return to Musii.',
    'Open browser',
  );
  if (!accepted || !context.mounted) return false;
  await ref.read(spotifyImportOwnerProvider.notifier).connect();
  return true;
}

class _SpotifyLinkPage extends ConsumerStatefulWidget {
  const _SpotifyLinkPage({required this.fileFallback});
  final Future<void> Function() fileFallback;

  @override
  ConsumerState<_SpotifyLinkPage> createState() => _SpotifyLinkPageState();
}

class _SpotifyLinkPageState extends ConsumerState<_SpotifyLinkPage> {
  final _link = TextEditingController();
  ImportSnapshot? _preview;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _link.dispose();
    super.dispose();
  }

  Future<void> _check() async {
    if (_busy) return;
    if (spotifyPlaylistId(_link.text) == null) {
      setState(
        () => _error = 'Enter a full open.spotify.com/playlist link or a Spotify playlist URI.',
      );
      return;
    }
    final link = _link.text;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (!await _connect(context, ref) || !mounted) return;
      final source = ref.read(spotifyPlaylistSourceProvider);
      final result = await source.read(link);
      if (mounted &&
          link == _link.text &&
          result.single.owner == source.owner) {
        setState(() => _preview = result.single);
      }
    } catch (error) {
      if (mounted) setState(() => _error = importError(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _clear() => setState(() {
    _preview = null;
    _error = null;
  });

  Future<void> _continue() async {
    if (_busy) return;
    final item = _preview;
    if (item == null) {
      await _check();
      return;
    }
    setState(() => _busy = true);
    try {
      await _continueWithSnapshots(context, ref, [item]);
    } catch (error) {
      if (mounted) await showImportError(context, error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final owner = ref.watch(spotifyImportOwnerProvider);
    final preview = _preview?.owner == owner ? _preview : null;
    return ImportFrame(
      title: 'Import from Spotify',
      body: ListView(
        children: [
          Row(
            children: [
              Expanded(
                child: CupertinoTextField(
                  controller: _link,
                  placeholder: 'open.spotify.com/playlist/…',
                  keyboardType: TextInputType.url,
                  autocorrect: false,
                  enableSuggestions: false,
                  onChanged: (_) => _clear(),
                  onSubmitted: (_) => _check(),
                ),
              ),
              CupertinoButton(
                onPressed: () async {
                  final data = await Clipboard.getData(Clipboard.kTextPlain);
                  if (!mounted) return;
                  final text = data?.text?.trim() ?? '';
                  if (text.isEmpty) {
                    setState(
                      () => _error = 'The clipboard has no playlist link.',
                    );
                  } else {
                    _link.text = text;
                    _clear();
                  }
                },
                child: const Text('Paste'),
              ),
            ],
          ),
          Text(
            'Use a link to your own Spotify playlist.',
            style: TextStyle(
              color: CupertinoColors.secondaryLabel.resolveFrom(context),
            ),
          ),
          if (_error case final error?) ...[
            const SizedBox(height: AppSpacing.md),
            Text(error),
          ],
          if (preview != null) ...[
            const SizedBox(height: AppSpacing.md),
            importPreview(
              preview.name,
              preview.songs.length,
              source: 'Spotify',
            ),
            SpotifyAttribution(id: preview.spotifyId!),
          ],
          if (_busy)
            ImportButton(
              'Cancel sign-in or loading',
              onPressed: ref.read(spotifyPlaylistSourceProvider).cancelSignIn,
            ),
          ImportButton(
            'Import from File',
            onPressed: _busy ? null : widget.fileFallback,
          ),
        ],
      ),
      actions: [
        ImportButton(
          preview == null ? 'Check playlist' : 'Continue',
          onPressed: _continue,
          busy: _busy,
          primary: true,
        ),
      ],
    );
  }
}

Future<bool> openSpotifyAttribution(String id, {bool isTrack = false}) =>
    launchUrl(
      Uri.https('open.spotify.com', '/${isTrack ? 'track' : 'playlist'}/$id'),
      mode: LaunchMode.externalApplication,
    );

class SpotifyAttribution extends StatelessWidget {
  const SpotifyAttribution({super.key, required this.id, this.isTrack = false});
  final String id;
  final bool isTrack;

  @override
  Widget build(BuildContext context) => ImportButton(
    'Open in Spotify',
    onPressed: () => openSpotifyAttribution(id, isTrack: isTrack),
  );
}

class _SpotifyAccountPage extends ConsumerStatefulWidget {
  const _SpotifyAccountPage({required this.fileFallback});
  final Future<void> Function() fileFallback;

  @override
  ConsumerState<_SpotifyAccountPage> createState() =>
      _SpotifyAccountPageState();
}

class _SpotifyAccountPageState extends ConsumerState<_SpotifyAccountPage> {
  final _selection = <String>{};
  final _loaded = <String, ImportSnapshot>{};
  List<SpotifyPlaylistSummary>? _playlists;
  String _filter = '';
  String? _error;
  bool _busy = false;
  String? _listOwner;

  Future<void> _load() async {
    if (_busy) return;
    setState(() {
      _error = null;
      _busy = true;
    });
    try {
      if (!await _connect(context, ref) || !mounted) return;
      final source = ref.read(spotifyPlaylistSourceProvider);
      final owner = source.owner;
      final playlists = await source.listOwned();
      if (mounted && owner == source.owner) {
        setState(() {
          if (_listOwner != owner) {
            _selection.clear();
            _loaded.clear();
          }
          _listOwner = owner;
          _playlists = playlists;
          _selection.retainAll(playlists.map((item) => item.id));
        });
      }
    } catch (error) {
      if (mounted) setState(() => _error = importError(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _selected() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final source = ref.read(spotifyPlaylistSourceProvider);
      final snapshots = <ImportSnapshot>[];
      final failed = <String>[];
      for (final item in (_playlists ?? []).where(
        (item) => _selection.contains(item.id),
      )) {
        try {
          final snapshot =
              _loaded[item.id] ??
              (await source.read('spotify:playlist:${item.id}')).single;
          if (!mounted || source.owner != snapshot.owner) return;
          _loaded[item.id] = snapshot;
          snapshots.add(snapshot);
        } catch (error) {
          failed.add('${item.name} — ${importError(error)}');
        }
      }
      if (!mounted) return;
      if (failed.isNotEmpty) {
        setState(() => _error = failed.join('\n'));
        if (snapshots.isEmpty ||
            !await confirmImportAction(
              context,
              'Some playlists are unavailable',
              '${snapshots.length} playlists are ready. You can retry the other selections when you return.',
              'Continue with available playlists',
            )) {
          return;
        }
      }
      if (mounted) {
        await pushImportPage<void>(
          context,
          _PlaylistPreview(snapshots: snapshots),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _disconnect() async {
    final accepted = await confirmImportAction(
      context,
      'Disconnect Spotify?',
      'This clears Spotify import drafts and unavailable Spotify metadata. Saved destination songs stay in your playlists.',
      'Disconnect',
      destructive: true,
    );
    if (!mounted || !accepted) return;
    try {
      await ref.read(spotifyImportOwnerProvider.notifier).disconnect();
      if (mounted) {
        setState(() {
          _listOwner = null;
          _playlists = null;
          _loaded.clear();
          _selection.clear();
          _error = null;
        });
      }
    } catch (error) {
      if (mounted) await showImportError(context, error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final owner = ref.watch(spotifyImportOwnerProvider);
    final playlists = owner != null && owner == _listOwner ? _playlists : null;
    final visible =
        playlists
            ?.where((item) => item.name.toLowerCase().contains(_filter))
            .toList() ??
        [];
    return ImportFrame(
      title: 'Spotify playlists',
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (owner == null)
                  const Text(
                    'Connect Spotify to select playlists you own. Musii requests read-only playlist access.',
                  ),
                if (owner != null)
                  ImportButton(
                    'Disconnect Spotify',
                    onPressed: _busy ? null : _disconnect,
                  ),
                if (_busy && owner == null)
                  ImportButton(
                    'Cancel sign-in',
                    onPressed: ref
                        .read(spotifyPlaylistSourceProvider)
                        .cancelSignIn,
                  ),
                if (_error case final error?) Text(error),
                if (playlists != null)
                  CupertinoSearchTextField(
                    placeholder: 'Find a playlist',
                    onChanged: (value) =>
                        setState(() => _filter = value.trim().toLowerCase()),
                  ),
                if (playlists != null && visible.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: Text(
                      playlists.isEmpty
                          ? 'No eligible playlists were found.'
                          : 'No playlists match your search.',
                    ),
                  ),
                if (playlists == null)
                  ImportButton(
                    'Import from File',
                    onPressed: _busy ? null : widget.fileFallback,
                  ),
              ],
            ),
          ),
          SliverList.builder(
            itemCount: visible.length,
            itemBuilder: (context, index) {
              final item = visible[index];
              return _selectionTile(
                context,
                item.name,
                item.count == null ? null : '${item.count} songs',
                _selection.contains(item.id),
                () {
                  if (_busy) return;
                  setState(() {
                    if (!_selection.add(item.id)) _selection.remove(item.id);
                  });
                },
              );
            },
          ),
        ],
      ),
      actions: [
        ImportButton(
          playlists == null
              ? owner == null
                    ? 'Connect Spotify'
                    : 'Load playlists'
              : 'Continue (${_selection.length})',
          onPressed: playlists == null
              ? _load
              : _selection.isEmpty
              ? null
              : _selected,
          primary: true,
          busy: _busy,
        ),
        if (playlists != null && _error != null)
          ImportButton('Reload playlists', onPressed: _busy ? null : _load),
      ],
    );
  }
}
