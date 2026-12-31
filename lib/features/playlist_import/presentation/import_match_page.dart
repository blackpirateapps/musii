import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/bootstrap/providers.dart';
import '../../../core/constants/app_constants.dart';
import '../../library/domain/entities/music_entities.dart';
import '../domain/playlist_import.dart';
import 'import_widgets.dart';
import 'playlist_import_providers.dart';

class ImportMatchPage extends ConsumerStatefulWidget {
  const ImportMatchPage({
    super.key,
    required this.song,
    required this.suggestions,
    required this.onConfirm,
    this.selected,
    this.onSkip,
    this.position,
    this.attribution,
    this.source = ImportSource.best,
  });

  final ImportSong song;
  final List<Track> suggestions;
  final Track? selected;
  final Future<void> Function()? onSkip;
  final Future<void> Function(Track) onConfirm;
  final String? position;
  final Widget? attribution;
  final ImportSource source;

  @override
  ConsumerState<ImportMatchPage> createState() => _ImportMatchPageState();
}

class _ImportMatchPageState extends ConsumerState<ImportMatchPage> {
  late final TextEditingController _query;
  late ImportSource _source;
  List<Track> _results = [];
  Track? _selected;
  Timer? _debounce;
  int _searchId = 0;
  bool _loading = true;
  bool _saving = false;
  bool _searched = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _query = TextEditingController();
    _source = widget.source;
    _initialize();
  }

  Future<void> _initialize() async {
    final searchId = ++_searchId;
    final tracks = await ref.read(playlistImportProvider).eligibleSuggestions([
      ?widget.selected,
      ...widget.suggestions.where((track) => track.id != widget.selected?.id),
    ]);
    if (!mounted || searchId != _searchId) return;
    setState(() {
      _results = tracks;
      _selected = tracks
          .where((track) => track.id == widget.selected?.id)
          .firstOrNull;
      _loading = false;
    });
    if (tracks.isEmpty) _schedule();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _query.dispose();
    super.dispose();
  }

  void _schedule({bool immediate = false}) {
    _debounce?.cancel();
    final id = ++_searchId;
    setState(() {
      _error = null;
      _loading = true;
      _selected = null;
      _searched = true;
    });
    final query = _query.text.trim();
    if (immediate) {
      unawaited(_search(id, query, _source));
    } else {
      _debounce = Timer(
        const Duration(milliseconds: 400),
        () => _search(id, query, _source),
      );
    }
  }

  Future<void> _search(int id, String query, ImportSource source) async {
    try {
      final coordinator = ref.read(playlistImportProvider);
      final tracks = await coordinator.search(widget.song, query, source);
      final eligible = await coordinator.eligibleSuggestions(tracks);
      if (!mounted || id != _searchId) return;
      setState(() {
        _results = eligible;
        _loading = false;
      });
    } catch (error) {
      if (!mounted || id != _searchId) return;
      setState(() {
        _loading = false;
        _error = importError(error);
      });
    }
  }

  Future<void> _confirm() async {
    final selected = _selected;
    if (selected == null || _saving) return;
    setState(() => _saving = true);
    try {
      await widget.onConfirm(selected);
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (mounted) await showImportError(context, error);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _skip() async {
    final skip = widget.onSkip;
    if (_saving || skip == null) return;
    final accepted = await confirmImportAction(
      context,
      'Skip on import?',
      'Musii will leave this occurrence out of the saved playlist.',
      'Skip on import',
      destructive: true,
    );
    if (!mounted || !accepted) return;
    setState(() => _saving = true);
    try {
      await skip();
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (mounted) await showImportError(context, error);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(currentUserProvider.select((value) => value.value?.id), (
      before,
      after,
    ) {
      if (before != after &&
          _results.any((track) => track.driveFileId != null)) {
        _schedule(immediate: true);
      }
    });
    final song = widget.song;
    return ImportFrame(
      title: 'Review match',
      trailing: widget.position == null
          ? null
          : Text(
              widget.position!,
              style: TextStyle(
                color: CupertinoColors.secondaryLabel.resolveFrom(context),
                fontSize: 14,
              ),
            ),
      body: ListView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        children: [
          ImportGroup(
            children: [
              ImportTile(
                title: song.title,
                subtitle: [
                  'Original entry',
                  song.artists,
                  song.album,
                  importDurationLabel(song.durationMs),
                ].where((part) => part.isNotEmpty).join(' · '),
                leading: const ImportCover(),
              ),
              ?widget.attribution,
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          CupertinoSearchTextField(
            controller: _query,
            placeholder: 'Search for a replacement',
            onChanged: (_) => _schedule(),
            onSubmitted: (_) => _schedule(immediate: true),
          ),
          const SizedBox(height: AppSpacing.sm),
          CupertinoSlidingSegmentedControl<ImportSource>(
            groupValue: _source,
            children: const {
              ImportSource.best: Padding(
                padding: EdgeInsets.all(6),
                child: Text('Both'),
              ),
              ImportSource.youtube: Padding(
                padding: EdgeInsets.all(6),
                child: Text('YouTube'),
              ),
              ImportSource.preferDrive: Padding(
                padding: EdgeInsets.all(6),
                child: Text('Drive'),
              ),
            },
            onValueChanged: (value) {
              if (value == null) return;
              setState(() => _source = value);
              _schedule(immediate: true);
            },
          ),
          ImportLabel(_searched ? 'Search results' : 'Suggested matches'),
          if (_loading)
            const Center(child: CupertinoActivityIndicator())
          else if (_error case final error?) ...[
            Text(error),
            ImportButton(
              'Retry search',
              onPressed: () => _schedule(immediate: true),
            ),
          ] else if (_results.isEmpty)
            const Text('No songs found. Try a different title or artist.')
          else
            ImportGroup(
              children: [
                for (final track in _results)
                  Semantics(
                    selected: _selected?.id == track.id,
                    child: ImportTile(
                      title: track.title,
                      subtitle: importTrackDetails(track),
                      leading: ImportCover(track: track, size: 54),
                      trailing: Icon(
                        _selected?.id == track.id
                            ? CupertinoIcons.largecircle_fill_circle
                            : CupertinoIcons.circle,
                        color: importAccent(context),
                        size: 22,
                      ),
                      onTap: () => setState(() => _selected = track),
                    ),
                  ),
              ],
            ),
        ],
      ),
      actions: [
        ImportButton(
          'Confirm Match',
          primary: true,
          busy: _saving,
          onPressed: _selected == null || _loading ? null : _confirm,
        ),
        if (widget.onSkip != null)
          ImportButton('Skip on import', onPressed: _saving ? null : _skip),
        ImportButton(
          'Skip for now',
          onPressed: _saving ? null : () => Navigator.pop(context),
        ),
      ],
    );
  }
}
