import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart' show listEquals;

import '../../../core/database/app_database.dart';
import '../../../core/database/tables.dart' show PlaylistImportEntries;
import '../../../core/error/failures.dart';
import '../../library/domain/entities/music_entities.dart';
import '../domain/playlist_import.dart';

typedef RemoteImportSession = ({
  String id,
  Future<String> Function(String, List<String>) create,
  Future<List<String>> Function(String) read,
  Future<void> Function(String, String) add,
});

typedef ImportPlan = ({
  List<ImportEntryRow> entries,
  int playable,
  int retained,
  int skipped,
  int duplicates,
});

extension ImportJobState on ImportJobRow {
  ImportState get phase => ImportState.values.byName(status);
  ImportOptions get settings => ImportOptions.decode(options);
  int? get remoteChecked =>
      int.tryParse(remoteOperation?.split(':').last ?? '');
}

extension ImportEntryState on ImportEntryRow {
  ImportSong get metadata => ImportSong.fromJson(jsonDecode(song) as Map);
  MatchState get outcome => MatchState.values.byName(status);
  bool get confirmed =>
      outcome == MatchState.matched || outcome == MatchState.manual;
  List<Track> get suggestions => [
    for (final candidate in jsonDecode(candidates) as List)
      _decodeTrack(candidate as Map),
  ];
  Track? get choice =>
      selected == null ? null : _decodeTrack(jsonDecode(selected!) as Map);
}

extension UnavailablePlaylistSong on UnavailablePlaylistRow {
  ImportSong get metadata => ImportSong.fromJson(jsonDecode(song) as Map);
}

Map<String, Object?> _encodeTrack(Track track) => {
  'id': track.id,
  'source': track.sourceId,
  'title': track.title,
  'artist': track.artistName,
  'album': track.albumName,
  'duration': track.durationMs,
  'video': track.youtubeVideoId,
  'drive': track.driveFileId,
  'artwork': track.artworkUrl,
  'explicit': track.explicit,
};

Track _decodeTrack(Map row) => Track(
  id: row['id'] as String,
  sourceId: row['source'] as String,
  title: row['title'] as String,
  normalizedTitle: normalizeImportText(row['title'] as String),
  artistName: row['artist'] as String?,
  albumName: row['album'] as String?,
  durationMs: row['duration'] as int,
  youtubeVideoId: row['video'] as String?,
  driveFileId: row['drive'] as String?,
  artworkUrl: row['artwork'] as String?,
  explicit: row['explicit'] as bool?,
);

class PlaylistImportCoordinator {
  PlaylistImportCoordinator({
    required AppDatabase database,
    required ImportLookup youtubeSearch,
    required ImportLookup driveSearch,
    required Future<Track?> Function(Track) eligible,
    required Future<void> Function(List<Track>) saveYouTube,
    required String? Function() spotifyOwner,
    required String? Function() driveScope,
    required RemoteImportSession? Function() remoteSession,
  }) : _db = database,
       _youtubeSearch = youtubeSearch,
       _driveSearch = driveSearch,
       _eligible = eligible,
       _saveYouTube = saveYouTube,
       _spotifyOwner = spotifyOwner,
       _driveScope = driveScope,
       _remoteSession = remoteSession;

  final AppDatabase _db;
  final ImportLookup _youtubeSearch;
  final ImportLookup _driveSearch;
  final Future<Track?> Function(Track) _eligible;
  final Future<void> Function(List<Track>) _saveYouTube;
  final String? Function() _spotifyOwner;
  final String? Function() _driveScope;
  final RemoteImportSession? Function() _remoteSession;
  final _random = Random.secure();
  Future<void>? _initialized;
  String? _worker;
  bool _stop = false;
  bool _disposed = false;
  final _saving = <String>{};
  final _repairing = <String>{};
  final _cancelledRepairs = <String>{};

  void dispose() {
    _disposed = true;
    _stop = true;
  }

  Future<void> get ready => _initialized ??= _restore();

  Future<void> _restore() => _db.transaction(() async {
    await (_db.update(
      _db.playlistImportJobs,
    )..where((row) => row.status.equals(ImportState.matching.name))).write(
      PlaylistImportJobsCompanion(status: Value(ImportState.paused.name)),
    );
    await (_db.update(
      _db.playlistImportJobs,
    )..where((row) => row.status.equals(ImportState.committing.name))).write(
      PlaylistImportJobsCompanion(status: Value(ImportState.review.name)),
    );
    final cutoff = DateTime.now().subtract(const Duration(days: 30));
    await (_db.delete(_db.playlistImportJobs)..where(
          (row) =>
              row.updatedAt.isSmallerThanValue(cutoff) &
              row.remoteOperation.isNull() &
              (row.status.equals(ImportState.completed.name).not() |
                  row.playlistId.isNull()),
        ))
        .go();
  });

  Stream<List<ImportJobRow>> watchJobs() async* {
    await ready;
    yield* (_db.select(_db.playlistImportJobs)
          ..orderBy([(row) => OrderingTerm.desc(row.updatedAt)])
          ..limit(100))
        .watch();
  }

  Stream<ImportJobRow?> watchJob(String id) async* {
    await ready;
    yield* (_db.select(
      _db.playlistImportJobs,
    )..where((row) => row.id.equals(id))).watchSingleOrNull();
  }

  SimpleSelectStatement<PlaylistImportEntries, ImportEntryRow> _entries(
    String id,
  ) => _db.select(_db.playlistImportEntries)
    ..where((row) => row.jobId.equals(id))
    ..orderBy([(row) => OrderingTerm.asc(row.ordinal)]);

  Stream<List<ImportEntryRow>> watchEntries(String id) => _entries(id).watch();
  Stream<List<UnavailablePlaylistRow>> watchUnavailable(String id) =>
      (_db.select(_db.playlistUnavailableEntries)
            ..where((row) => row.playlistId.equals(id))
            ..orderBy([(row) => OrderingTerm.asc(row.sortOrder)]))
          .watch();

  Stream<ImportJobRow?> watchProvenance(String id) => (_db.select(
    _db.playlistImportJobs,
  )..where((row) => row.playlistId.equals(id))).watchSingleOrNull();

  Future<ImportJobRow?> previous(String key) async {
    await ready;
    return (_db.select(_db.playlistImportJobs)
          ..where(
            (row) =>
                row.sourceKey.equals(key) &
                (row.status.equals(ImportState.completed.name).not() |
                    row.playlistId.isNotNull()),
          )
          ..orderBy([(row) => OrderingTerm.desc(row.updatedAt)])
          ..limit(1))
        .getSingleOrNull();
  }

  Future<List<String>> createDrafts(
    List<ImportSnapshot> snapshots, {
    bool anotherCopy = false,
  }) async {
    await ready;
    return _db.transaction(() async {
      final ids = <String>[];
      for (final snapshot in snapshots) {
        if (snapshot.owner != null && snapshot.owner != _spotifyOwner()) {
          throw const AuthenticationFailure(
            'Reconnect the Spotify account that owns this playlist.',
          );
        }
        final existing = anotherCopy ? null : await previous(snapshot.key);
        if (existing != null) {
          ids.add(existing.id);
          continue;
        }
        final id =
            'import_${base64Url.encode(List.generate(18, (_) => _random.nextInt(256)))}';
        final job = PlaylistImportJobsCompanion.insert(
          id: id,
          sourceKey: snapshot.key,
          spotifyId: Value(snapshot.spotifyId),
          sourceAccount: Value(snapshot.owner),
          name: snapshot.name,
          status: ImportState.settings.name,
          options: const ImportOptions().encode(),
          updatedAt: DateTime.now(),
        );
        await _db.into(_db.playlistImportJobs).insert(job);
        await _db.batch((batch) {
          batch.insertAll(_db.playlistImportEntries, [
            for (final (ordinal, song) in snapshot.songs.indexed)
              PlaylistImportEntriesCompanion.insert(
                jobId: id,
                ordinal: ordinal,
                song: jsonEncode(song.toJson()),
                status: MatchState.pending.name,
              ),
          ]);
        });
        ids.add(id);
      }
      return ids;
    });
  }

  Future<ImportJobRow> _job(String id, {bool checkAccount = true}) async {
    final job = await (_db.select(
      _db.playlistImportJobs,
    )..where((row) => row.id.equals(id))).getSingleOrNull();
    if (job == null) {
      throw const ValidationFailure('This import is no longer available.');
    }
    if (checkAccount &&
        job.sourceAccount != null &&
        job.sourceAccount != _spotifyOwner()) {
      throw const AuthenticationFailure(
        'Reconnect the Spotify account that owns this playlist.',
      );
    }
    return job;
  }

  Future<void> saveSettings(
    String id,
    String name,
    ImportOptions options,
  ) async {
    final title = name.trim();
    if (title.isEmpty || title.runes.length > 200) {
      throw const ValidationFailure(
        'Enter a playlist name of up to 200 characters.',
      );
    }
    await _db.transaction(() async {
      final job = await _job(id);
      if (_saving.contains(id) ||
          job.phase != ImportState.settings &&
              job.phase != ImportState.review ||
          job.remoteOperation != null) {
        throw const ValidationFailure(
          'These settings cannot be edited during this stage.',
        );
      }
      if (job.phase == ImportState.review &&
          options.source != job.settings.source) {
        await (_db.update(_db.playlistImportEntries)..where(
              (row) =>
                  row.jobId.equals(id) &
                  row.status.isNotIn([
                    MatchState.manual.name,
                    MatchState.skipped.name,
                  ]),
            ))
            .write(
              const PlaylistImportEntriesCompanion(
                status: Value('pending'),
                candidates: Value('[]'),
                selected: Value(null),
                failure: Value(null),
              ),
            );
        await _setState(id, ImportState.paused);
      }
      await _update(
        id,
        PlaylistImportJobsCompanion(
          name: Value(title),
          options: Value(options.encode()),
        ),
      );
    });
  }

  Future<void> start(String id, {bool retryFailures = false}) async {
    await ready;
    if (_worker != null || _repairing.isNotEmpty) {
      throw const ValidationFailure(
        'Pause the other import or wait for it to finish.',
      );
    }
    if (_saving.contains(id)) {
      throw const ValidationFailure('This playlist is being saved.');
    }
    _worker = id;
    _stop = false;
    try {
      await _db.transaction(() async {
        final job = await _job(id);
        final phase = job.phase;
        if (phase != ImportState.settings &&
            phase != ImportState.paused &&
            !(retryFailures &&
                phase == ImportState.review &&
                job.remoteOperation == null)) {
          throw const ValidationFailure('This import is ready for review.');
        }
        await _setState(id, ImportState.matching);
      });
    } catch (_) {
      _worker = null;
      rethrow;
    }
    unawaited(_match(id, retryFailures: retryFailures));
  }

  Future<void> _match(String id, {required bool retryFailures}) async {
    final cache = <String, MatchResult>{};
    try {
      final job = await _job(id);
      final entries = await _entries(id).get();
      final options = job.settings;
      String? currentDrive() =>
          options.source == ImportSource.youtube ? null : _driveScope();
      final drive = currentDrive();
      for (final entry in entries) {
        if (_stop ||
            drive != currentDrive() ||
            (job.sourceAccount != null &&
                job.sourceAccount != _spotifyOwner())) {
          break;
        }
        if (entry.outcome != MatchState.pending &&
            !(retryFailures && entry.outcome == MatchState.failed)) {
          continue;
        }
        final metadata = entry.metadata;
        final key = metadata.lookupKey;
        MatchResult result;
        String? failure;
        try {
          result = cache[key] ?? await _lookup(metadata, options.source);
          if (cache.length < 1000) cache[key] = result;
        } on AppFailure catch (error) {
          failure = error.message;
          result = (
            state: MatchState.failed,
            candidates: <Track>[],
            selected: null,
          );
        } catch (_) {
          failure = 'The catalog lookup failed. Retry when your connection is available.';
          result = (
            state: MatchState.failed,
            candidates: <Track>[],
            selected: null,
          );
        }
        if (_stop ||
            drive != currentDrive() ||
            (job.sourceAccount != null &&
                job.sourceAccount != _spotifyOwner())) {
          break;
        }
        await _db.transaction(() async {
          if (_stop || _disposed) return;
          await _writeEntry(entry, result, failure: failure);
          await _update(id, const PlaylistImportJobsCompanion());
        });
        if (failure != null) {
          // Preserve a failed outcome and pause before making more requests.
          // Retrying explicitly processes this entry and the untouched remainder.
          _stop = true;
          break;
        }
      }
      if (!_disposed) {
        await (_db.update(_db.playlistImportJobs)..where(
              (row) =>
                  row.id.equals(id) &
                  row.status.equals(ImportState.matching.name),
            ))
            .write(
              PlaylistImportJobsCompanion(
                status: Value(
                  _stop ||
                          drive != currentDrive() ||
                          (job.sourceAccount != null &&
                              job.sourceAccount != _spotifyOwner())
                      ? ImportState.paused.name
                      : ImportState.review.name,
                ),
              ),
            );
      }
    } catch (_) {
      if (!_disposed) {
        try {
          await (_db.update(_db.playlistImportJobs)..where(
                (row) =>
                    row.id.equals(id) &
                    row.status.equals(ImportState.matching.name),
              ))
              .write(
                PlaylistImportJobsCompanion(
                  status: Value(ImportState.paused.name),
                ),
              );
        } catch (_) {
          // The last committed entry remains the durable checkpoint.
        }
      }
    } finally {
      _worker = null;
    }
  }

  Future<MatchResult> _lookup(ImportSong song, ImportSource source) async {
    if (song.unsupported != null) {
      return (
        state: MatchState.unsupported,
        candidates: <Track>[],
        selected: null,
      );
    }
    final drive = source == ImportSource.youtube
        ? <Track>[]
        : await _driveSearch(song, '');
    if (source == ImportSource.preferDrive) {
      final local = rankImportCandidates(song, drive.map(ImportCandidate.new));
      if (local.selected != null) return local;
    }
    final youtube = await _youtubeSearch(song, '').timeout(
      const Duration(seconds: 30),
      onTimeout: () => throw const NetworkFailure(
        'YouTube Music timed out. Retry to continue matching.',
      ),
    );
    return rankImportCandidates(
      song,
      [...drive, ...youtube].map(ImportCandidate.new),
    );
  }

  Future<List<Track>> search(
    ImportSong song,
    String query,
    ImportSource mode,
  ) async {
    final drive = _driveScope();
    final tracks = <Track>[];
    AppFailure? failure;
    if (mode != ImportSource.youtube) {
      try {
        tracks.addAll(await _driveSearch(song, query));
      } on AppFailure catch (error) {
        failure = error;
      }
    }
    if (mode != ImportSource.preferDrive) {
      try {
        tracks.addAll(await _youtubeSearch(song, query));
      } on AppFailure catch (error) {
        failure = error;
      }
    }
    if (tracks.isEmpty && failure != null) throw failure;
    return [
      for (final track in tracks)
        if (track.driveFileId == null || drive == _driveScope()) track,
    ];
  }

  Future<List<Track>> eligibleSuggestions(List<Track> tracks) async => [
    for (final track in tracks) ?await _eligible(track),
  ];

  Future<void> _writeEntry(
    ImportEntryRow entry,
    MatchResult result, {
    String? failure,
  }) =>
      (_db.update(_db.playlistImportEntries)..where(
            (row) =>
                row.jobId.equals(entry.jobId) &
                row.ordinal.equals(entry.ordinal),
          ))
          .write(
            PlaylistImportEntriesCompanion(
              status: Value(result.state.name),
              candidates: Value(
                jsonEncode(result.candidates.map(_encodeTrack).toList()),
              ),
              selected: Value(
                result.selected == null
                    ? null
                    : jsonEncode(_encodeTrack(result.selected!)),
              ),
              failure: Value(failure),
            ),
          );

  Future<void> decide(ImportEntryRow entry, Track track) =>
      _db.transaction(() async {
        final job = await _job(entry.jobId);
        if (_saving.contains(job.id) ||
            job.phase != ImportState.review ||
            job.remoteOperation != null) {
          throw const ValidationFailure(
            'This import is no longer open for changes.',
          );
        }
        final eligible = await _eligible(track);
        if (eligible == null) {
          throw const ValidationFailure('This song is no longer available.');
        }
        await _writeEntry(entry, (
          state: MatchState.manual,
          candidates: entry.suggestions,
          selected: eligible,
        ));
        await _update(job.id, const PlaylistImportJobsCompanion());
      });

  Future<void> skip(ImportEntryRow entry) => _db.transaction(() async {
    final job = await _job(entry.jobId);
    if (_saving.contains(job.id) ||
        job.phase != ImportState.review ||
        job.remoteOperation != null) {
      throw const ValidationFailure(
        'This import is no longer open for changes.',
      );
    }
    await _writeEntry(entry, (
      state: MatchState.skipped,
      candidates: <Track>[],
      selected: null,
    ));
    await _update(job.id, const PlaylistImportJobsCompanion());
  });

  Future<void> pause(String id) async {
    if (_worker != id) return;
    _stop = true;
    await _db.transaction(() async {
      final job = await _job(id, checkAccount: false);
      if (job.phase == ImportState.matching) {
        await _setState(id, ImportState.paused);
      }
    });
  }

  Future<void> reviewIncomplete(String id) => _db.transaction(() async {
    final job = await _job(id);
    if (job.phase != ImportState.paused) {
      throw const ValidationFailure(
        'Pause matching before opening an incomplete review.',
      );
    }
    await _setState(id, ImportState.review);
  });

  Future<void> cancel(String id) async {
    if (_saving.contains(id)) {
      throw const ValidationFailure('Wait for the save attempt to finish.');
    }
    if (_worker == id) _stop = true;
    await _db.transaction(() async {
      final job = await _job(id, checkAccount: false);
      if (job.phase == ImportState.completed || job.remoteOperation != null) {
        throw const ValidationFailure(
          'This import already has a destination or a pending remote operation.',
        );
      }
      await _deleteJob(id);
    });
  }

  Future<void> disconnectSpotify(String? owner) =>
      _clearSpotifyData((job) => owner == null || job.sourceAccount == owner);

  Future<void> clearOtherSpotifyAccounts(String owner) =>
      _clearSpotifyData((job) => job.sourceAccount != owner);

  Future<void> _clearSpotifyData(bool Function(ImportJobRow) shouldClear) =>
      _db.transaction(() async {
        final jobs = await (_db.select(
          _db.playlistImportJobs,
        )..where((row) => row.sourceAccount.isNotNull())).get();
        for (final job in jobs.where(shouldClear)) {
          if (_worker == job.id) _stop = true;
          if (job.phase == ImportState.completed && job.playlistId != null) {
            if (_repairing.contains(job.playlistId)) {
              _cancelledRepairs.add(job.playlistId!);
            }
            await (_db.delete(_db.playlistUnavailableEntries)..where(
                  (row) =>
                      row.playlistId.equals(job.playlistId!) &
                      row.spotify.equals(true),
                ))
                .go();
            await _update(
              job.id,
              PlaylistImportJobsCompanion(
                sourceKey: Value('retained:${job.id}'),
                spotifyId: const Value(null),
                sourceAccount: const Value(null),
                retained: const Value(0),
              ),
            );
          } else {
            await _deleteJob(job.id);
          }
        }
      });

  Future<void> _deleteJob(String id) => (_db.delete(
    _db.playlistImportJobs,
  )..where((row) => row.id.equals(id))).go();

  static ImportPlan plan(List<ImportEntryRow> source, ImportOptions options) {
    final seen = <String>{};
    final ordered = <ImportEntryRow>[];
    var playable = 0;
    var retained = 0;
    var skipped = 0;
    var duplicates = 0;
    for (final row in source) {
      final track = row.choice;
      if (track == null) {
        if (options.keepUnavailable && row.outcome != MatchState.skipped) {
          retained++;
        } else {
          skipped++;
          continue;
        }
      } else {
        if (options.deduplicate && !seen.add(track.id)) {
          duplicates++;
          continue;
        }
        playable++;
      }
      ordered.add(row);
    }
    if (!options.preserveOrder) {
      final labels = <int, String>{};
      for (final row in ordered) {
        final song = row.metadata;
        labels[row.ordinal] = [
          song.album,
          song.artists,
          song.title,
        ].map(normalizeImportText).join('\u0000');
      }
      ordered.sort((a, b) {
        final comparison = labels[a.ordinal]!.compareTo(labels[b.ordinal]!);
        return comparison == 0 ? a.ordinal.compareTo(b.ordinal) : comparison;
      });
    }
    return (
      entries: ordered,
      playable: playable,
      retained: retained,
      skipped: skipped,
      duplicates: duplicates,
    );
  }

  Future<void> commit(String id, {bool localOnly = false}) async {
    if (!_saving.add(id)) return;
    try {
      var job = await _job(id);
      if (job.phase == ImportState.completed) return;
      if (job.phase != ImportState.review) {
        throw const ValidationFailure(
          'Finish matching or open the completed review first.',
        );
      }
      final entries = await _entries(id).get();
      final plan = PlaylistImportCoordinator.plan(entries, job.settings);
      if (plan.entries.isEmpty) {
        throw const ValidationFailure(
          'Resolve a song or keep unavailable entries before saving.',
        );
      }
      final checked = <String, Track>{};
      for (final row in plan.entries) {
        if (row.choice case final candidate?) {
          if (checked.containsKey(candidate.id)) continue;
          final current = await _eligible(candidate);
          if (current == null) {
            await _writeEntry(row, (
              state: MatchState.missing,
              candidates: [],
              selected: null,
            ));
            throw const ValidationFailure(
              'A selected song is no longer available. Review the updated result.',
            );
          }
          checked[current.id] = current;
        }
      }

      final wantsRemote = job.settings.sync && !localOnly;
      String? remoteId;
      if (wantsRemote) remoteId = await _sync(job, plan);

      await _db.transaction(() async {
        job = await _job(id);
        if (job.phase == ImportState.completed) return;
        final playlistId = 'pl_${job.id}';
        final now = DateTime.now();
        final canonical = <String, String>{};
        for (final track in checked.values) {
          final current = await _eligible(track);
          if (current == null) {
            throw const ValidationFailure(
              'A selected song is no longer available. Review and try again.',
            );
          }
          canonical[track.id] = await _register(current);
        }
        _checkSource(job);
        if (wantsRemote && _remoteSession()?.id != job.remoteSession) {
          throw const AuthenticationFailure(
            'The YouTube Music account changed. Retry verification when connected.',
          );
        }
        await _db
            .into(_db.playlists)
            .insert(
              PlaylistsCompanion.insert(
                id: playlistId,
                name: job.name,
                trackCount: Value(plan.playable),
                youtubePlaylistId: Value(remoteId),
                createdAt: now,
                updatedAt: now,
              ),
            );
        await _db.batch((batch) {
          for (final (order, row) in plan.entries.indexed) {
            final occurrence = '${job.id}_${row.ordinal}';
            if (row.choice case final track?) {
              batch.insert(
                _db.playlistTracks,
                PlaylistTracksCompanion.insert(
                  id: occurrence,
                  playlistId: playlistId,
                  trackId: canonical[track.id]!,
                  sortOrder: order,
                  addedAt: now,
                ),
              );
            } else {
              batch.insert(
                _db.playlistUnavailableEntries,
                PlaylistUnavailableEntriesCompanion.insert(
                  id: occurrence,
                  playlistId: playlistId,
                  sortOrder: order,
                  song: row.song,
                  reason: _reason(row),
                  spotify: Value(job.spotifyId != null),
                ),
              );
            }
          }
        });
        await (_db.delete(
          _db.playlistImportEntries,
        )..where((row) => row.jobId.equals(id))).go();
        await _update(
          id,
          PlaylistImportJobsCompanion(
            playlistId: Value(playlistId),
            status: Value(ImportState.completed.name),
            added: Value(plan.playable),
            retained: Value(plan.retained),
            skipped: Value(plan.skipped),
            duplicates: Value(plan.duplicates),
            remoteSession: const Value(null),
            remoteOperation: Value(wantsRemote ? null : job.remoteOperation),
          ),
        );
      });
    } catch (error) {
      await (_db.update(_db.playlistImportJobs)..where(
            (row) =>
                row.id.equals(id) &
                row.status.equals(ImportState.committing.name),
          ))
          .write(
            PlaylistImportJobsCompanion(status: Value(ImportState.review.name)),
          );
      if (error is AppFailure) rethrow;
      throw const DatabaseFailure(
        'The playlist could not be saved. Reopen the import and try again.',
      );
    } finally {
      _saving.remove(id);
    }
  }

  Future<String> _sync(ImportJobRow job, ImportPlan plan) async {
    final remote = _remoteSession();
    if (remote == null ||
        (job.remoteSession != null && job.remoteSession != remote.id)) {
      throw const AuthenticationFailure(
        'Connect the same YouTube Music session or choose to save locally.',
      );
    }
    final videos = [
      for (final row in plan.entries) ?row.choice?.youtubeVideoId,
    ];
    if (videos.isEmpty ||
        videos.length != plan.entries.length ||
        videos.toSet().length != videos.length ||
        job.name.contains('<') ||
        job.name.contains('>')) {
      throw const ValidationFailure(
        'Sync needs distinct YouTube Music songs and a name without < or >. Save locally or change your result.',
      );
    }
    var remoteId = job.remotePlaylistId;
    var operation = job.remoteOperation;
    if (operation != null && remoteId == null) {
      throw const ValidationFailure(
        'YouTube Music may already have created the playlist. Check your YouTube Music library or save a local copy.',
      );
    }

    void checkSessions() {
      _checkSource(job);
      if (_remoteSession()?.id != remote.id) {
        throw const AuthenticationFailure(
          'The YouTube Music account changed. Reconnect to verify the remote playlist.',
        );
      }
    }

    final firstBatch = min(videos.length, 50);
    await _setState(job.id, ImportState.committing);
    if (remoteId == null) {
      checkSessions();
      await _update(
        job.id,
        PlaylistImportJobsCompanion(
          remoteOperation: const Value('createPending'),
          remoteSession: Value(remote.id),
        ),
      );
      try {
        checkSessions();
      } on AppFailure {
        await _journal(job.id, null, clearSession: true);
        rethrow;
      }
      remoteId = await remote.create(
        job.name,
        videos.take(firstBatch).toList(),
      );
      operation = 'verify:$firstBatch';
      await _update(
        job.id,
        PlaylistImportJobsCompanion(
          remoteOperation: Value(operation),
          remotePlaylistId: Value(remoteId),
        ),
      );
    }

    final pendingAdd = operation?.startsWith('addPending:') ?? false;
    final recorded =
        int.tryParse(operation?.split(':').last ?? '') ?? firstBatch;
    checkSessions();
    final existing = await remote.read(remoteId);
    final expectedLength = pendingAdd ? recorded + 1 : recorded;
    if (expectedLength > videos.length ||
        !listEquals(existing, videos.take(expectedLength).toList())) {
      if (pendingAdd && listEquals(existing, videos.take(recorded).toList())) {
        throw const ValidationFailure(
          'The last YouTube Music add could still be pending. Retry verification later or save locally.',
        );
      }
      throw const ValidationFailure(
        'YouTube Music could not verify the saved track order. Retry verification or save locally.',
      );
    }
    if (pendingAdd) await _journal(job.id, 'verify:$expectedLength');

    for (var index = expectedLength; index < videos.length; index++) {
      checkSessions();
      await _journal(job.id, 'addPending:$index');
      try {
        checkSessions();
      } on AppFailure {
        await _journal(job.id, 'verify:$index');
        rethrow;
      }
      await remote.add(remoteId, videos[index]);
      await _journal(job.id, 'verify:${index + 1}');
    }
    if (videos.length != expectedLength) {
      checkSessions();
      if (!listEquals(await remote.read(remoteId), videos)) {
        throw const ValidationFailure(
          'YouTube Music could not verify the saved track order. Retry verification or save locally.',
        );
      }
    }
    checkSessions();
    return remoteId;
  }

  Future<void> _journal(
    String id,
    String? operation, {
    bool clearSession = false,
  }) => _update(
    id,
    PlaylistImportJobsCompanion(
      remoteOperation: Value(operation),
      remoteSession: clearSession ? const Value(null) : const Value.absent(),
    ),
  );

  void _checkSource(ImportJobRow job) {
    if (job.sourceAccount != null && job.sourceAccount != _spotifyOwner()) {
      throw const AuthenticationFailure(
        'The Spotify account changed. Reconnect to continue.',
      );
    }
  }

  String _reason(ImportEntryRow row) => switch (row.outcome) {
    MatchState.unsupported =>
      row.metadata.unsupported ?? 'Unsupported source entry',
    MatchState.failed || MatchState.pending => 'Catalog check incomplete',
    MatchState.review => 'Match needs confirmation',
    _ => 'No suitable match found',
  };

  Future<String> _register(Track track) async {
    final video = track.youtubeVideoId;
    if (video == null) return track.id;
    await _saveYouTube([track]);
    final canonical = await (_db.select(
      _db.tracks,
    )..where((row) => row.youtubeVideoId.equals(video))).getSingleOrNull();
    if (canonical == null) {
      throw const DatabaseFailure(
        'Could not register this YouTube Music song.',
      );
    }
    return canonical.id;
  }

  Future<void> replace(
    UnavailablePlaylistRow row,
    Track selected,
  ) => _db.transaction(() async {
    final placeholders = _db.playlistUnavailableEntries;
    final current =
        await (_db.select(placeholders)..where(
              (entry) =>
                  entry.id.equals(row.id) &
                  entry.playlistId.equals(row.playlistId),
            ))
            .getSingleOrNull();
    final playlist = await (_db.select(
      _db.playlists,
    )..where((entry) => entry.id.equals(row.playlistId))).getSingleOrNull();
    if (playlist == null || current == null) {
      throw const ValidationFailure(
        'This unavailable entry is no longer in the playlist.',
      );
    }
    if (playlist.youtubePlaylistId != null) {
      throw const ValidationFailure(
        'This linked playlist cannot replace a song at a specific position.',
      );
    }
    if (current.spotify &&
        !await _canOpenSpotifyDestination(current.playlistId)) {
      throw const AuthenticationFailure(
        'Reconnect the Spotify account that owns this entry.',
      );
    }
    final track = await _eligible(selected);
    if (track == null) {
      throw const ValidationFailure('This song is no longer available.');
    }
    final id = await _register(track);
    final now = DateTime.now();
    await _db
        .into(_db.playlistTracks)
        .insert(
          PlaylistTracksCompanion.insert(
            id: current.id,
            playlistId: current.playlistId,
            trackId: id,
            sortOrder: current.sortOrder,
            addedAt: now,
          ),
        );
    await removeUnavailable(current);
    await (_db.update(
      _db.playlists,
    )..where((entry) => entry.id.equals(playlist.id))).write(
      PlaylistsCompanion(
        trackCount: Value(playlist.trackCount + 1),
        updatedAt: Value(now),
      ),
    );
  });

  Future<void> removeUnavailable(UnavailablePlaylistRow row) =>
      (_db.delete(_db.playlistUnavailableEntries)..where(
            (entry) =>
                entry.id.equals(row.id) &
                entry.playlistId.equals(row.playlistId),
          ))
          .go();

  Future<bool> _canOpenSpotifyDestination(String playlistId) async {
    final owner = _spotifyOwner();
    if (owner == null) return false;
    final record =
        await (_db.select(_db.playlistImportJobs)..where(
              (row) =>
                  row.playlistId.equals(playlistId) &
                  row.sourceAccount.equals(owner),
            ))
            .getSingleOrNull();
    return record != null && owner == _spotifyOwner();
  }

  void cancelRepair(String playlistId) => _cancelledRepairs.add(playlistId);

  Future<void> retryUnavailable(
    String playlistId, {
    required void Function(int checked, int total) onProgress,
  }) async {
    if (!_repairing.add(playlistId)) return;
    final scope = _driveScope();
    _cancelledRepairs.remove(playlistId);
    try {
      if (_worker != null) {
        throw const ValidationFailure(
          'Pause the active import before retrying unavailable songs.',
        );
      }
      final stored = await watchUnavailable(playlistId).first;
      final spotifyAllowed =
          stored.any((row) => row.spotify) &&
          await _canOpenSpotifyDestination(playlistId);
      final rows = stored
          .where((row) => !row.spotify || spotifyAllowed)
          .toList();
      onProgress(0, rows.length);
      for (final (index, row) in rows.indexed) {
        if (_cancelledRepairs.contains(playlistId) || scope != _driveScope()) {
          return;
        }
        if (row.metadata.unsupported == null &&
            (!row.spotify || await _canOpenSpotifyDestination(playlistId))) {
          final result = await _lookup(row.metadata, ImportSource.best);
          if (_cancelledRepairs.contains(playlistId) ||
              scope != _driveScope()) {
            return;
          }
          if (result.selected case final track?) await replace(row, track);
        }
        onProgress(index + 1, rows.length);
      }
    } finally {
      _repairing.remove(playlistId);
      _cancelledRepairs.remove(playlistId);
    }
  }

  Future<void> _setState(String id, ImportState state) =>
      _update(id, PlaylistImportJobsCompanion(status: Value(state.name)));

  Future<void> _update(String id, PlaylistImportJobsCompanion changes) =>
      (_db.update(_db.playlistImportJobs)..where((row) => row.id.equals(id)))
          .write(changes.copyWith(updatedAt: Value(DateTime.now())));
}
