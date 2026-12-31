import 'dart:async';
import 'dart:math' as math;

import 'package:drift/drift.dart' show Value;
import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/bootstrap/providers.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/database/app_database.dart';
import '../../library/domain/entities/music_entities.dart';
import '../data/playlist_import_coordinator.dart';
import '../domain/playlist_import.dart';
import 'import_match_page.dart';
import 'import_widgets.dart';
import 'playlist_import_page.dart';
import 'playlist_import_providers.dart';

class ImportJobPage extends ConsumerStatefulWidget {
  const ImportJobPage({super.key, required this.id});
  final String id;

  @override
  ConsumerState<ImportJobPage> createState() => _ImportJobPageState();
}

class _ImportJobPageState extends ConsumerState<ImportJobPage> {
  bool _busy = false;
  bool _edit = false;
  bool _cancelling = false;

  PlaylistImportCoordinator get _coordinator =>
      ref.read(playlistImportProvider);

  Future<void> _perform(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } catch (error) {
      if (mounted) await showImportError(context, error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _cancel() async {
    final accepted = await confirmImportAction(
      context,
      'Discard this import?',
      'Its saved matching progress and review decisions will be removed.',
      'Discard import',
      destructive: true,
    );
    if (!mounted || !accepted) return;
    setState(() => _cancelling = true);
    await _perform(() async {
      await _coordinator.cancel(widget.id);
      if (mounted) importAnother(context);
    });
    if (mounted) setState(() => _cancelling = false);
  }

  Future<void> _commit(
    ImportJobRow job,
    ImportPlan plan, {
    bool localOnly = false,
  }) async {
    if (_busy) return;
    final message = [
      if (plan.playable > 0) '${plan.playable} playable songs will be saved.',
      if (plan.retained > 0)
        '${plan.retained} songs will be kept as unavailable entries for later review.',
      if (plan.skipped > 0)
        '${plan.skipped} unresolved entries will be omitted.',
      if (plan.duplicates > 0)
        '${plan.duplicates} repeated matches will be removed.',
      if (job.settings.sync && !localOnly)
        'Musii will create and verify a private YouTube Music playlist.',
      if (localOnly && job.remoteOperation != null) 'A playlist may already exist in YouTube Music. Saving a local copy will leave it there.',
    ].join(' ');
    final accepted = await confirmImportAction(
      context,
      localOnly
          ? 'Save locally without sync?'
          : plan.playable == 0
          ? 'Save an unavailable-only playlist?'
          : 'Save this playlist?',
      message,
      localOnly ? 'Save locally' : 'Save Playlist',
    );
    if (!mounted || !accepted) return;
    await _perform(() => _coordinator.commit(job.id, localOnly: localOnly));
  }

  @override
  Widget build(BuildContext context) {
    final record = ref.watch(importJobProvider(widget.id));
    final owner = ref.watch(spotifyImportOwnerProvider);
    if (_cancelling) {
      return const ImportFrame(
        title: 'Playlist import',
        body: Center(child: CupertinoActivityIndicator()),
      );
    }
    return record.when(
      loading: () => const ImportFrame(
        title: 'Playlist import',
        body: Center(child: CupertinoActivityIndicator()),
      ),
      error: (error, _) => ImportFrame(
        title: 'Playlist import',
        body: Text(importError(error)),
        actions: [
          ImportButton(
            'Retry',
            onPressed: () => ref.invalidate(importJobProvider(widget.id)),
          ),
        ],
      ),
      data: (job) {
        if (job == null) {
          return const ImportFrame(
            title: 'Playlist import',
            body: Text('This import is no longer available.'),
          );
        }
        if (job.sourceAccount != null && job.sourceAccount != owner) {
          return ImportFrame(
            title: 'Spotify import',
            body: const Text(
              'Connect the Spotify account that owns this playlist to resume.',
            ),
            actions: [
              ImportButton(
                'Connect Spotify',
                primary: true,
                busy: _busy,
                onPressed: () => _perform(
                  ref.read(spotifyImportOwnerProvider.notifier).connect,
                ),
              ),
              ImportButton(
                'Cancel sign-in',
                onPressed: _busy
                    ? ref.read(spotifyPlaylistSourceProvider).cancelSignIn
                    : null,
              ),
            ],
          );
        }
        if (job.phase == ImportState.completed) return _complete(job);
        final entries = ref.watch(importEntriesProvider(job.id));
        return entries.when(
          loading: () => const ImportFrame(
            title: 'Playlist import',
            body: Center(child: CupertinoActivityIndicator()),
          ),
          error: (error, _) => ImportFrame(
            title: 'Playlist import',
            body: Text(importError(error)),
          ),
          data: (rawRows) {
            final rows = _visibleMatches(rawRows, ref);
            return switch (job.phase) {
              ImportState.settings => _settings(job, rows.length),
              ImportState.matching ||
              ImportState.paused => _progress(job, rows),
              ImportState.review =>
                _edit ? _settings(job, rows.length) : _review(job, rows),
              ImportState.committing => ImportFrame(
                title: 'Saving playlist',
                body: Column(
                  children: [
                    importPreview(job.name, rows.length),
                    const SizedBox(height: AppSpacing.lg),
                    const CupertinoActivityIndicator(),
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      job.remoteChecked == null
                          ? 'Creating a private YouTube Music playlist.'
                          : '${job.remoteChecked} songs recorded in the YouTube Music save.',
                    ),
                  ],
                ),
              ),
              ImportState.completed => _complete(job),
            };
          },
        );
      },
    );
  }

  Widget _settings(ImportJobRow job, int count) => _SettingsPage(
    key: ValueKey(job.id),
    job: job,
    count: count,
    busy: _busy,
    onSave: (name, options) {
      return _perform(() async {
        if (job.phase == ImportState.review &&
            options.source != job.settings.source) {
          final proceed = await confirmImportAction(
            context,
            'Search with a different source?',
            'Musii will check automatic matches again and keep your confirmed replacements.',
            'Search again',
          );
          if (!proceed || !mounted) return;
        }
        await _coordinator.saveSettings(job.id, name, options);
        if (mounted) setState(() => _edit = false);
        if (job.phase == ImportState.settings ||
            options.source != job.settings.source) {
          await _coordinator.start(job.id);
        }
      });
    },
  );

  Widget _progress(ImportJobRow job, List<ImportEntryRow> rows) {
    final counts = _Counts(rows);
    final percent = rows.isEmpty
        ? 0
        : (counts.checked * 100 / rows.length).floor();
    final paused = job.phase == ImportState.paused;
    final failure = rows
        .where((row) => row.failure != null)
        .firstOrNull
        ?.failure;
    return ImportFrame(
      title: 'Finding matches',
      body: ListView(
        children: [
          importPreview(job.name, rows.length, cover: counts.cover),
          const SizedBox(height: AppSpacing.md),
          Center(
            child: Semantics(
              label:
                  '$percent percent, ${counts.checked} of ${rows.length} songs checked',
              child: ExcludeSemantics(
                child: SizedBox(
                  height: 112,
                  width: 112,
                  child: CustomPaint(
                    painter: _ProgressRing(
                      percent / 100,
                      importAccent(context),
                    ),
                    child: Center(
                      child: Text(
                        '$percent%',
                        style: const TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Center(
            child: Text('${counts.checked} of ${rows.length} songs checked'),
          ),
          const SizedBox(height: AppSpacing.md),
          counts.group(context),
          if (paused && failure != null) ...[
            const SizedBox(height: AppSpacing.md),
            Text(failure),
          ],
          if (counts.sample.isNotEmpty) ...[
            const ImportLabel('Recently matched'),
            _sample(counts, rows, job),
          ],
        ],
      ),
      actions: [
        if (paused && failure != null)
          ImportButton(
            'Retry matching',
            primary: true,
            busy: _busy,
            onPressed: () =>
                _perform(() => _coordinator.start(job.id, retryFailures: true)),
          )
        else
          ImportButton(
            paused ? 'Resume' : 'Pause',
            primary: true,
            busy: _busy,
            onPressed: () => _perform(
              () => paused
                  ? _coordinator.start(job.id)
                  : _coordinator.pause(job.id),
            ),
          ),
        ImportButton(
          paused ? 'Back to imports' : 'Run in Background',
          onPressed: _busy ? null : () => importAnother(context),
        ),
        if (paused && counts.checked > 0)
          ImportButton(
            'Review checked songs',
            onPressed: _busy
                ? null
                : () => _perform(() => _coordinator.reviewIncomplete(job.id)),
          ),
        ImportButton('Cancel import', onPressed: _busy ? null : _cancel),
      ],
    );
  }

  Widget _sample(_Counts counts, List<ImportEntryRow> rows, ImportJobRow job) =>
      ImportGroup(
        children: [
          for (final row in counts.sample)
            if (row.choice case final track?)
              ImportTile(
                title: track.title,
                subtitle: importTrackDetails(track),
                leading: ImportCover(track: track, size: 46),
                trailing: const Icon(
                  CupertinoIcons.checkmark_circle_fill,
                  color: CupertinoColors.systemGreen,
                ),
                onTap:
                    job.phase == ImportState.review &&
                        job.remoteOperation == null
                    ? () => _openMatches(job, [row], 'Matched songs')
                    : null,
              ),
        ],
      );

  void _openMatches(
    ImportJobRow job,
    List<ImportEntryRow> rows,
    String title, {
    Set<MatchState>? outcomes,
    bool unresolvedOnly = false,
  }) {
    pushImportPage<void>(
      context,
      _ReviewList(
        id: job.id,
        rows: rows,
        title: title,
        outcomes: outcomes,
        unresolvedOnly: unresolvedOnly,
      ),
    );
  }

  Widget _review(ImportJobRow job, List<ImportEntryRow> rows) {
    final counts = _Counts(rows);
    final options = job.settings;
    final plan = PlaylistImportCoordinator.plan(rows, options);
    final unresolved = rows.length - counts.matched - counts.skipped;
    final syncCompatible =
        plan.playable > 0 &&
        plan.retained == 0 &&
        plan.entries.every((row) => row.choice?.youtubeVideoId != null) &&
        plan.entries.map((row) => row.choice?.youtubeVideoId).toSet().length ==
            plan.playable;
    final allowChanges = job.remoteOperation == null;
    return ImportFrame(
      title: 'Review import',
      body: ListView(
        children: [
          importPreview(job.name, rows.length, cover: counts.cover),
          const SizedBox(height: AppSpacing.md),
          counts.bar(context, rows.length),
          const SizedBox(height: AppSpacing.md),
          counts.group(
            context,
            open: !allowChanges
                ? null
                : (outcomes, label) {
                    _openMatches(
                      job,
                      rows
                          .where((row) => outcomes.contains(row.outcome))
                          .toList(),
                      label,
                      outcomes: outcomes,
                    );
                  },
          ),
          if (job.spotifyId case final source?) SpotifyAttribution(id: source),
          if (counts.sample.isNotEmpty) ...[
            const ImportLabel('Matched songs'),
            _sample(counts, rows, job),
          ],
          if (unresolved > 0) ...[
            const SizedBox(height: AppSpacing.md),
            Text(
              options.keepUnavailable
                  ? '$unresolved unresolved entries will be kept for later repair.'
                  : '$unresolved unresolved entries will be omitted.',
            ),
          ],
          if (plan.duplicates > 0)
            Text('${plan.duplicates} repeated matches will be removed.'),
          if (job.remoteOperation == 'createPending') ...[
            const SizedBox(height: AppSpacing.md),
            const Text(
              'YouTube Music may already have created a playlist. Check your YouTube Music library before taking further action.',
            ),
          ] else if (job.remotePlaylistId != null) ...[
            const SizedBox(height: AppSpacing.md),
            const Text(
              'A remote playlist was created. Retry verification to link it or save a local copy.',
            ),
          ] else if (options.sync && !syncCompatible) ...[
            const SizedBox(height: AppSpacing.md),
            const Text(
              'Sync requires distinct YouTube Music songs. Keep the full result by saving locally.',
            ),
          ],
          if (allowChanges)
            ImportButton(
              'Edit import settings',
              onPressed: _busy ? null : () => setState(() => _edit = true),
            ),
          if (allowChanges && counts.failed > 0)
            ImportButton(
              'Retry catalog checks',
              onPressed: _busy
                  ? null
                  : () => _perform(
                      () => _coordinator.start(job.id, retryFailures: true),
                    ),
            ),
          if (allowChanges)
            ImportButton('Discard import', onPressed: _busy ? null : _cancel),
        ],
      ),
      actions: [
        ImportButton(
          job.remotePlaylistId != null
              ? 'Retry sync verification'
              : plan.playable == 0
              ? 'Save unavailable playlist'
              : 'Import ${plan.playable} ${plan.playable == 1 ? 'Song' : 'Songs'}',
          primary: true,
          busy: _busy,
          onPressed:
              plan.entries.isEmpty ||
                  job.remoteOperation == 'createPending' ||
                  options.sync && !syncCompatible
              ? null
              : () => _commit(job, plan),
        ),
        if (options.sync && plan.entries.isNotEmpty)
          ImportButton(
            'Save locally without sync',
            onPressed: _busy ? null : () => _commit(job, plan, localOnly: true),
          ),
        if (allowChanges && unresolved > 0)
          ImportButton(
            'Review $unresolved unresolved songs',
            onPressed: _busy
                ? null
                : () => _openMatches(
                    job,
                    rows
                        .where(
                          (row) =>
                              row.choice == null &&
                              row.outcome != MatchState.skipped,
                        )
                        .toList(),
                    'Unresolved songs',
                    unresolvedOnly: true,
                  ),
          ),
      ],
    );
  }

  Widget _complete(ImportJobRow job) {
    final id = job.playlistId;
    final cover = id == null
        ? null
        : ref.watch(playlistTracksProvider(id)).value?.firstOrNull;
    return ImportFrame(
      title: '',
      body: ListView(
        children: [
          Center(
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: importAccent(context).withValues(alpha: .12),
              ),
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Icon(
                  CupertinoIcons.check_mark_circled_solid,
                  size: 62,
                  color: importAccent(context),
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Center(
            child: Semantics(
              header: true,
              child: Text(
                'Import complete',
                textAlign: TextAlign.center,
                style: CupertinoTheme.of(context)
                    .textTheme
                    .navLargeTitleTextStyle,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Center(child: ImportCover(track: cover, size: 145)),
          const SizedBox(height: AppSpacing.md),
          Center(
            child: Text(
              job.name,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          ImportGroup(
            children: [
              ImportTile(
                title: '${job.added} songs added',
                icon: CupertinoIcons.music_note,
              ),
              if (job.retained > 0)
                ImportTile(
                  title: '${job.retained} unavailable',
                  icon: CupertinoIcons.exclamationmark_circle,
                ),
              if (job.skipped > 0)
                ImportTile(
                  title: '${job.skipped} omitted',
                  icon: CupertinoIcons.minus_circle,
                ),
              if (job.duplicates > 0)
                ImportTile(
                  title: '${job.duplicates} repeated matches removed',
                  icon: CupertinoIcons.layers,
                ),
              if (job.settings.sync &&
                  job.remoteOperation == null &&
                  job.remotePlaylistId != null)
                const ImportTile(
                  title: 'Linked to YouTube Music',
                  icon: CupertinoIcons.link,
                ),
              if (job.remoteOperation != null)
                const ImportTile(
                  title: 'Local copy saved',
                  subtitle: 'Check YouTube Music for the earlier sync attempt.',
                  icon: CupertinoIcons.info,
                ),
            ],
          ),
        ],
      ),
      actions: [
        ImportButton(
          'Open Playlist',
          primary: true,
          onPressed: job.playlistId == null
              ? null
              : () => openImportedPlaylist(context, job.playlistId!),
        ),
        ImportButton('Import Another', onPressed: () => importAnother(context)),
      ],
    );
  }
}

class _SettingsPage extends ConsumerStatefulWidget {
  const _SettingsPage({
    super.key,
    required this.job,
    required this.count,
    required this.onSave,
    required this.busy,
  });

  final ImportJobRow job;
  final int count;
  final Future<void> Function(String name, ImportOptions options) onSave;
  final bool busy;

  @override
  ConsumerState<_SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends ConsumerState<_SettingsPage> {
  late ImportOptions _options = widget.job.settings;
  late final _name = TextEditingController(text: widget.job.name);

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _saveDraft() {
    if (widget.job.phase != ImportState.settings ||
        widget.busy ||
        _name.text.trim().isEmpty) {
      return;
    }
    unawaited(_writeDraft(_name.text, _options));
  }

  Future<void> _writeDraft(String name, ImportOptions options) async {
    try {
      await ref
          .read(playlistImportProvider)
          .saveSettings(widget.job.id, name, options);
    } catch (_) {
      // Find Matches saves the current form again and reports storage errors.
    }
  }

  void _changeOptions(ImportOptions options) {
    setState(() => _options = options);
    _saveDraft();
  }

  Widget _option(
    String title,
    String subtitle,
    bool value,
    ValueChanged<bool>? apply,
  ) => ImportTile(
    title: title,
    subtitle: subtitle,
    trailing: Semantics(
      label: title,
      child: CupertinoSwitch(
        value: value,
        activeTrackColor: importAccent(context),
        onChanged: apply,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final connected = ref.watch(activeYouTubeMusicAccountProvider) != null;
    final indexed =
        ref.watch(savedMusicSourceProvider).value?.lastSyncedAt != null;
    final edited = widget.job.phase == ImportState.review;
    return ImportFrame(
      title: 'Import settings',
      body: ListView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        children: [
          importPreview(
            widget.job.name,
            widget.count,
            source: widget.job.spotifyId == null ? 'File' : 'Spotify',
          ),
          if (widget.job.spotifyId case final id?) SpotifyAttribution(id: id),
          const SizedBox(height: AppSpacing.md),
          Semantics(
            label: 'Playlist name',
            child: CupertinoTextField(
              controller: _name,
              placeholder: 'Playlist name',
              maxLength: 200,
              onChanged: (_) {
                setState(() {});
                _saveDraft();
              },
            ),
          ),
          const ImportLabel('Music source'),
          ImportGroup(
            children: [
              for (final (source, title, subtitle) in [
                (
                  ImportSource.youtube,
                  'YouTube Music',
                  'Search the YouTube Music song catalog.',
                ),
                (
                  ImportSource.preferDrive,
                  'Prefer Google Drive',
                  indexed
                      ? 'Check indexed Drive songs first.'
                      : 'Drive is unavailable. YouTube Music will be used.',
                ),
                (
                  ImportSource.best,
                  'Best available match',
                  'Compare songs across both available sources.',
                ),
              ])
                Semantics(
                  selected: _options.source == source,
                  child: ImportTile(
                    title: title,
                    subtitle: subtitle,
                    leading: Icon(
                      _options.source == source
                          ? CupertinoIcons.largecircle_fill_circle
                          : CupertinoIcons.circle,
                      size: 22,
                      color: importAccent(context),
                    ),
                    onTap: () =>
                        _changeOptions(_options.copyWith(source: source)),
                  ),
                ),
            ],
          ),
          const ImportLabel('Import options'),
          ImportGroup(
            children: [
              _option(
                'Preserve song order',
                'Keep the original playlist order.',
                _options.preserveOrder,
                (value) =>
                    _changeOptions(_options.copyWith(preserveOrder: value)),
              ),
              _option(
                'Remove duplicates',
                'Keep the first occurrence of each confirmed recording.',
                _options.deduplicate,
                (value) =>
                    _changeOptions(_options.copyWith(deduplicate: value)),
              ),
              _option(
                'Keep unmatched songs',
                'Keep unavailable entries for later repair.',
                _options.keepUnavailable,
                (value) =>
                    _changeOptions(_options.copyWith(keepUnavailable: value)),
              ),
              _option(
                'Sync with YouTube Music',
                connected
                    ? 'Only distinct YouTube Music songs can be synced.'
                    : 'Connect YouTube Music to link this playlist.',
                _options.sync,
                !connected && !_options.sync
                    ? null
                    : (value) => _changeOptions(_options.copyWith(sync: value)),
              ),
            ],
          ),
        ],
      ),
      actions: [
        ImportButton(
          edited && widget.job.settings.source == _options.source
              ? 'Save settings'
              : 'Find Matches',
          primary: true,
          busy: widget.busy,
          onPressed: _name.text.trim().isEmpty
              ? null
              : () => widget.onSave(_name.text, _options),
        ),
      ],
    );
  }
}

class _ReviewList extends ConsumerStatefulWidget {
  const _ReviewList({
    required this.id,
    required this.rows,
    required this.title,
    this.outcomes,
    this.unresolvedOnly = false,
  });
  final String id;
  final List<ImportEntryRow> rows;
  final String title;
  final Set<MatchState>? outcomes;
  final bool unresolvedOnly;

  @override
  ConsumerState<_ReviewList> createState() => _ReviewListState();
}

class _ReviewListState extends ConsumerState<_ReviewList> {
  String _filter = '';

  @override
  Widget build(BuildContext context) {
    final job = ref.watch(importJobProvider(widget.id)).value;
    final ordinals = widget.rows.map((row) => row.ordinal).toSet();
    final rows =
        _visibleMatches(
              ref.watch(importEntriesProvider(widget.id)).value ?? widget.rows,
              ref,
            )
            .where(
              (row) =>
                  ordinals.contains(row.ordinal) &&
                  (widget.outcomes?.contains(row.outcome) ?? true) &&
                  (!widget.unresolvedOnly ||
                      row.choice == null &&
                          row.outcome != MatchState.skipped) &&
                  normalizeImportText(row.metadata.query).contains(_filter),
            )
            .toList();
    final locked =
        job == null ||
        job.remoteOperation != null ||
        job.sourceAccount != null &&
            job.sourceAccount != ref.watch(spotifyImportOwnerProvider);
    return ImportFrame(
      title: widget.title,
      body: locked
          ? const Text('This review is no longer available.')
          : Column(
              children: [
                CupertinoSearchTextField(
                  placeholder: 'Find a song',
                  onChanged: (value) =>
                      setState(() => _filter = normalizeImportText(value)),
                ),
                const SizedBox(height: AppSpacing.md),
                Expanded(
                  child: ListView.builder(
                    itemCount: rows.length,
                    itemBuilder: (context, index) {
                      final row = rows[index];
                      final song = row.metadata;
                      final track = row.choice;
                      final attribution = job.spotifyId;
                      return ImportTile(
                        title: track?.title ?? song.title,
                        subtitle: track == null
                            ? [song.artists, song.unsupported, row.failure]
                                  .whereType<String>()
                                  .where((part) => part.isNotEmpty)
                                  .join(' · ')
                            : importTrackDetails(track),
                        leading: ImportCover(track: track, size: 48),
                        onTap: () => pushImportPage<bool>(
                          context,
                          ImportMatchPage(
                            song: song,
                            selected: track,
                            suggestions: row.suggestions,
                            position: '${index + 1} of ${rows.length}',
                            source:
                                job.settings.source == ImportSource.preferDrive
                                ? ImportSource.best
                                : job.settings.source,
                            attribution: attribution == null
                                ? null
                                : SpotifyAttribution(id: attribution),
                            onSkip: () =>
                                ref.read(playlistImportProvider).skip(row),
                            onConfirm: (track) => ref
                                .read(playlistImportProvider)
                                .decide(row, track),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
    );
  }
}

List<ImportEntryRow> _visibleMatches(List<ImportEntryRow> rows, WidgetRef ref) {
  if (!rows.any(
    (row) => row.selected != null && row.choice?.driveFileId != null,
  )) {
    return rows;
  }
  final drive =
      ref.watch(importDriveMembershipProvider).value ?? const <String>{};
  return rows.map((row) {
    final track = row.choice;
    if (track?.driveFileId != null && !drive.contains(track!.id)) {
      return row.copyWith(
        status: MatchState.missing.name,
        selected: const Value(null),
        candidates: '[]',
      );
    }
    return row;
  }).toList();
}

class _Counts {
  _Counts(List<ImportEntryRow> rows)
    : matched = rows
          .where(
            (row) =>
                row.outcome == MatchState.matched ||
                row.outcome == MatchState.manual,
          )
          .length,
      review = rows.where((row) => row.outcome == MatchState.review).length,
      missing = rows.where((row) => row.outcome == MatchState.missing).length,
      unsupported = rows
          .where((row) => row.outcome == MatchState.unsupported)
          .length,
      skipped = rows.where((row) => row.outcome == MatchState.skipped).length,
      failed = rows.where((row) => row.outcome == MatchState.failed).length,
      checked = rows.where((row) => row.outcome != MatchState.pending).length,
      sample = rows.reversed
          .where((row) => row.selected != null)
          .take(3)
          .toList()
          .reversed
          .toList();

  final int matched, review, missing, unsupported, failed, skipped, checked;
  final List<ImportEntryRow> sample;
  Track? get cover => sample.firstOrNull?.choice;

  Widget group(
    BuildContext context, {
    void Function(Set<MatchState>, String)? open,
  }) {
    final items = [
      (
        matched,
        'Matched',
        CupertinoIcons.checkmark_circle_fill,
        CupertinoColors.systemGreen,
        {MatchState.matched, MatchState.manual},
      ),
      (
        review,
        'Needs review',
        CupertinoIcons.exclamationmark_triangle_fill,
        CupertinoColors.systemOrange,
        {MatchState.review},
      ),
      (
        missing,
        'Not found',
        CupertinoIcons.xmark_circle,
        CupertinoColors.systemRed,
        {MatchState.missing},
      ),
      if (unsupported > 0)
        (
          unsupported,
          'Unsupported',
          CupertinoIcons.minus_circle,
          CupertinoColors.systemGrey,
          {MatchState.unsupported},
        ),
      if (skipped > 0)
        (
          skipped,
          'Skipped',
          CupertinoIcons.minus_circle,
          CupertinoColors.systemGrey,
          {MatchState.skipped},
        ),
      if (failed > 0)
        (
          failed,
          'Catalog check failed',
          CupertinoIcons.exclamationmark_circle,
          CupertinoColors.systemOrange,
          {MatchState.failed},
        ),
    ];
    return ImportGroup(
      children: [
        for (final (count, label, icon, color, states) in items)
          ImportTile(
            title: '$count $label',
            icon: icon,
            iconColor: color.resolveFrom(context),
            onTap: open == null || count == 0
                ? null
                : () => open(states, label),
          ),
      ],
    );
  }

  Widget bar(BuildContext context, int total) => ExcludeSemantics(
    child: ClipRRect(
      borderRadius: BorderRadius.circular(AppRadii.artwork),
      child: SizedBox(
        height: 12,
        child: Row(
          children: [
            if (matched > 0)
              Expanded(
                flex: matched,
                child: const ColoredBox(color: CupertinoColors.systemGreen),
              ),
            if (review > 0)
              Expanded(
                flex: review,
                child: const ColoredBox(color: CupertinoColors.systemOrange),
              ),
            if (total > matched + review)
              Expanded(
                flex: total - matched - review,
                child: ColoredBox(color: importAccent(context)),
              ),
          ],
        ),
      ),
    ),
  );
}

class _ProgressRing extends CustomPainter {
  const _ProgressRing(this.value, this.color);
  final double value;
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final arc = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 9
      ..strokeCap = StrokeCap.round;
    final rect = Rect.fromLTWH(6, 6, size.width - 12, size.height - 12);
    canvas.drawOval(rect, arc..color = color.withValues(alpha: .18));
    if (value > 0) {
      canvas.drawArc(
        rect,
        -math.pi / 2,
        value * 2 * math.pi,
        false,
        arc..color = color,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _ProgressRing oldDelegate) =>
      oldDelegate.value != value || oldDelegate.color != color;
}
