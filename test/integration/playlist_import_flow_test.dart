import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:musii/core/database/app_database.dart';
import 'package:musii/core/error/failures.dart';
import 'package:musii/features/library/domain/entities/music_entities.dart';
import 'package:musii/features/playlist_import/data/file_playlist_source.dart';
import 'package:musii/features/playlist_import/data/playlist_import_coordinator.dart';
import 'package:musii/features/playlist_import/domain/playlist_import.dart';
import 'package:musii/features/playlists/data/repositories/playlist_repository_impl.dart';

Track candidate(ImportSong song, {String? suffix, int? duration}) {
  final recording = (suffix ?? song.title.split(' ').last).padLeft(11, 'A');
  return Track(
    id: 'youtube_$recording',
    title: song.title,
    normalizedTitle: normalizeImportText(song.title),
    sourceId: 'source_youtube_music',
    youtubeVideoId: recording,
    artistName: song.artists,
    albumName: song.album,
    durationMs: duration ?? song.durationMs,
  );
}

Future<void> saveTracks(AppDatabase db, List<Track> tracks) =>
    db.batch((batch) {
      for (final track in tracks) {
        batch.insert(
          db.tracks,
          TracksCompanion.insert(
            id: track.id,
            title: track.title,
            normalizedTitle: track.normalizedTitle,
            sourceId: track.sourceId,
            youtubeVideoId: Value(track.youtubeVideoId),
            artistName: Value(track.artistName),
            durationMs: Value(track.durationMs),
            createdAt: DateTime(2026),
            updatedAt: DateTime(2026),
          ),
          mode: InsertMode.insertOrIgnore,
        );
      }
    });

PlaylistImportCoordinator coordinator(
  AppDatabase db,
  ImportLookup search, {
  Future<void> Function(List<Track>)? save,
  RemoteImportSession? Function()? remote,
  ImportLookup? drive,
  Future<Track?> Function(Track)? eligible,
  String? Function()? spotify,
}) => PlaylistImportCoordinator(
  database: db,
  youtubeSearch: search,
  driveSearch: drive ?? (_, _) async => [],
  eligible: eligible ?? (track) async => track,
  saveYouTube: save ?? (tracks) => saveTracks(db, tracks),
  spotifyOwner: spotify ?? () => null,
  driveScope: () => null,
  remoteSession: remote ?? () => null,
);

ImportSnapshot fixture(int count) {
  final csv = StringBuffer('title,artist,album,duration_ms\n');
  for (var i = 0; i < count; i++) {
    csv.writeln('Fictional song $i,Sample Artist,Sample Album,200000');
  }
  return FilePlaylistSource.parse((
    name: 'Travel.csv',
    bytes: Uint8List.fromList(utf8.encode(csv.toString())),
  )).single;
}

Future<ImportJobRow> phase(
  PlaylistImportCoordinator coordinator,
  String id,
  ImportState state,
) => coordinator
    .watchJob(id)
    .firstWhere((job) => job?.phase == state)
    .then((job) => job!);

void main() {
  test('120-song file resolves 117 playable occurrences and repairs a placeholder in place', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final import = coordinator(db, (song, _) async {
      final number = int.parse(song.title.split(' ').last);
      if (number >= 117) return [];
      return [candidate(song, duration: number >= 108 ? 0 : song.durationMs)];
    });
    final source = fixture(120);
    final id = (await import.createDrafts([source])).single;
    expect((await import.createDrafts([source])).single, id);
    await import.start(id);
    await phase(import, id, ImportState.review);
    final entries = await import.watchEntries(id).first;
    expect(
      entries.where((e) => e.outcome == MatchState.matched),
      hasLength(108),
    );
    expect(entries.where((e) => e.outcome == MatchState.review), hasLength(9));
    expect(entries.where((e) => e.outcome == MatchState.missing), hasLength(3));

    for (final entry in entries.where((e) => e.outcome == MatchState.review)) {
      await import.decide(entry, entry.suggestions.single);
    }
    await Future.wait([import.commit(id), import.commit(id)]);
    final done = await phase(import, id, ImportState.completed);
    expect(done.added, 117);
    expect(done.retained, 3);
    expect(await import.watchEntries(id).first, isEmpty);
    expect((await db.select(db.playlists).get()).single.trackCount, 117);
    final repository = PlaylistRepositoryImpl(database: db);
    final destination = done.playlistId!;
    final tracks = await repository.watchPlaylistEntries(destination).first;
    expect(
      tracks.map((entry) => entry.track.title),
      source.songs.take(117).map((song) => song.title),
    );
    final missing = await import.watchUnavailable(destination).first;
    expect(missing.map((row) => row.sortOrder), [117, 118, 119]);

    await repository.reorderPlaylistTracks(destination, 0, 1);
    await repository.removePlaylistEntry(destination, tracks[2].id);
    await repository.addTrackToPlaylist(destination, tracks.first.track.id);
    await import.replace(missing[1], candidate(missing[1].metadata));

    final after = await repository.watchPlaylistEntries(destination).first;
    expect(after.take(2).map((entry) => entry.id), [
      tracks[1].id,
      tracks[0].id,
    ]);
    expect(after[after.length - 2].id, missing[1].id);
    expect(after.last.track.id, tracks.first.track.id);
    expect(
      (await import.watchUnavailable(destination).first).map(
        (row) => row.sortOrder,
      ),
      [117, 119],
    );
    expect(
      (await repository.watchPlaylists().first).single.trackCount,
      after.length,
    );
    await repository.deletePlaylist(destination);
    expect(await import.watchUnavailable(destination).first, isEmpty);
    expect(await import.previous(source.key), isNull);
    expect(await db.select(db.tracks).get(), isNotEmpty);
  });

  test(
    'paused progress restores at 77 of 120 across a database reopen',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'musii-import-resume',
      );
      addTearDown(() => directory.delete(recursive: true));
      final path = File('${directory.path}/data.sqlite');
      var database = AppDatabase(NativeDatabase(path));
      final inflight = Completer<List<Track>>();
      final entered = Completer<void>();
      final before = coordinator(database, (song, _) async {
        if (song.title.endsWith(' 77')) {
          entered.complete();
          return inflight.future;
        }
        return [candidate(song)];
      });
      final id = (await before.createDrafts([fixture(120)])).single;
      await before.start(id);
      await entered.future;
      await before.pause(id);
      final snapshot = await before.watchEntries(id).first;
      expect(
        snapshot.where((row) => row.outcome == MatchState.matched),
        hasLength(77),
      );
      before.dispose();
      inflight.complete([candidate(snapshot[77].metadata)]);
      await database.close();

      database = AppDatabase(NativeDatabase(path));
      addTearDown(database.close);
      final titles = <String>[];
      final restored = coordinator(database, (song, _) async {
        titles.add(song.title);
        return [candidate(song)];
      });
      await phase(restored, id, ImportState.paused);
      await restored.start(id);
      await phase(restored, id, ImportState.review);
      expect(titles.length, 43);
      expect(titles.first, 'Fictional song 77');
      await restored.cancel(id);
      expect(await database.select(database.playlists).get(), isEmpty);
    },
  );

  test(
    'records outages separately and does not repeat completed provider checks',
    () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final lookedUp = <String>[];
      var available = false;
      final import = coordinator(db, (song, _) async {
        lookedUp.add(song.title);
        if (!available && song.title.endsWith(' 1')) {
          throw const NetworkFailure('Catalog rate limited');
        }
        return [candidate(song)];
      });
      final id = (await import.createDrafts([fixture(3)])).single;
      await import.start(id);
      await phase(import, id, ImportState.paused);
      final failed = await import.watchEntries(id).first;
      expect(failed.map((row) => row.outcome), [
        MatchState.matched,
        MatchState.failed,
        MatchState.pending,
      ]);
      available = true;
      await import.start(id, retryFailures: true);
      await phase(import, id, ImportState.review);
      expect(lookedUp.where((title) => title.endsWith(' 0')), hasLength(1));
      expect((await import.watchEntries(id).first).map((row) => row.outcome), [
        MatchState.matched,
        MatchState.matched,
        MatchState.matched,
      ]);
    },
  );

  test('duplicate policy affects only the destination and preserves first occurrence', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final calls = <String>[];
    final import = coordinator(db, (song, _) async {
      calls.add(song.title);
      return [candidate(song)];
    });
    final source = fixture(3);
    final repeated = ImportSnapshot(
      key: 'repeats',
      name: source.name,
      songs: [
        source.songs[0],
        source.songs[1],
        source.songs[0],
        source.songs[2],
      ],
    );
    for (final dedup in [false, true]) {
      final job = (await import.createDrafts([
        repeated,
      ], anotherCopy: dedup)).single;
      await import.saveSettings(
        job,
        'Repeat',
        ImportOptions(deduplicate: dedup),
      );
      await import.start(job);
      await phase(import, job, ImportState.review);
      await import.commit(job);
      final record = await phase(import, job, ImportState.completed);
      expect(record.added, dedup ? 3 : 4);
      expect(record.duplicates, dedup ? 1 : 0);
      final repository = PlaylistRepositoryImpl(database: db);
      final rows = await repository
          .watchPlaylistEntries(record.playlistId!)
          .first;
      expect(rows.map((row) => row.id).toSet(), hasLength(rows.length));
      expect(rows.map((row) => row.track.title), [
        repeated.songs[0].title,
        repeated.songs[1].title,
        if (!dedup) repeated.songs[0].title,
        repeated.songs[3].title,
      ]);
    }
    expect(calls, hasLength(6));
    expect(await db.select(db.tracks).get(), hasLength(3));
    expect(await db.select(db.playlists).get(), hasLength(2));
  });

  test('Drive preference accepts a strong local match; fallback creates a mixed playlist', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final source = fixture(2);
    final local = Track(
      id: 'drive-local',
      driveFileId: 'local',
      sourceId: 'drive',
      title: source.songs.first.title,
      normalizedTitle: source.songs.first.title,
      artistName: source.songs.first.artists,
      durationMs: source.songs.first.durationMs,
    );
    await db
        .into(db.tracks)
        .insert(
          TracksCompanion.insert(
            id: local.id,
            driveFileId: Value(local.driveFileId),
            sourceId: local.sourceId,
            title: local.title,
            normalizedTitle: local.normalizedTitle,
            createdAt: DateTime(2026),
            updatedAt: DateTime(2026),
          ),
        );
    final found = <String>[];
    final import = coordinator(db, (song, _) async {
      found.add(song.title);
      return [candidate(song)];
    }, drive: (song, _) async => [local]);
    final id = (await import.createDrafts([source])).single;
    await import.saveSettings(
      id,
      'Mixed',
      const ImportOptions(source: ImportSource.preferDrive, sync: true),
    );
    await import.start(id);
    await phase(import, id, ImportState.review);
    expect(found, [source.songs.last.title]);
    await expectLater(import.commit(id), throwsA(isA<AppFailure>()));
    await import.commit(id, localOnly: true);
    final done = await phase(import, id, ImportState.completed);
    final repo = PlaylistRepositoryImpl(database: db);
    final tracks = await repo.watchPlaylistTracks(done.playlistId!).first;
    expect(tracks.first.driveFileId, 'local');
    expect(tracks.last.youtubeVideoId, isNotEmpty);
  });

  test('remote create success and local transaction failure recover by verifying the same ID', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    var localFailure = true;
    var creates = 0;
    List<String> videos = [];
    var session = 'session';
    RemoteImportSession remote() => (
      id: session,
      create: (_, ids) async {
        creates++;
        videos = ids;
        return 'remote';
      },
      add: (_, _) async => throw StateError('No additional songs expected'),
      read: (id) async {
        expect(id, 'remote');
        return videos;
      },
    );
    final import = coordinator(
      db,
      (song, _) async => [candidate(song)],
      remote: remote,
      save: (tracks) async {
        await saveTracks(db, tracks);
        if (localFailure) throw const DatabaseFailure('Disk full');
      },
    );
    final id = (await import.createDrafts([fixture(2)])).single;
    await import.saveSettings(id, 'Linked', const ImportOptions(sync: true));
    await import.start(id);
    await phase(import, id, ImportState.review);
    await expectLater(import.commit(id), throwsA(isA<DatabaseFailure>()));
    expect(await db.select(db.playlists).get(), isEmpty);
    expect(await db.select(db.tracks).get(), isEmpty);
    expect(
      (await phase(import, id, ImportState.review)).remotePlaylistId,
      'remote',
    );
    session = 'another account';
    await expectLater(import.commit(id), throwsA(isA<AuthenticationFailure>()));
    localFailure = false;
    session = 'session';
    await import.commit(id);
    expect(creates, 1);
    expect(
      (await db.select(db.playlists).get()).single.youtubePlaylistId,
      'remote',
    );
  });

  test(
    'unknown remote result is never blindly replayed and can save locally',
    () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      var creates = 0;
      final import = coordinator(
        db,
        (song, _) async => [candidate(song)],
        remote: () => (
          id: 'session',
          create: (_, _) async {
            creates++;
            throw const NetworkFailure('Response lost');
          },
          read: (_) async => throw StateError('Unknown remote ID'),
          add: (_, _) async => throw StateError('Unknown remote ID'),
        ),
      );
      final id = (await import.createDrafts([fixture(1)])).single;
      await import.saveSettings(
        id,
        'Remote attempt',
        const ImportOptions(sync: true),
      );
      await import.start(id);
      await phase(import, id, ImportState.review);
      await expectLater(import.commit(id), throwsA(isA<NetworkFailure>()));
      await expectLater(import.commit(id), throwsA(isA<ValidationFailure>()));
      await import.commit(id, localOnly: true);
      expect(creates, 1);
      expect(
        (await db.select(db.playlists).get()).single.youtubePlaylistId,
        isNull,
      );
      expect(
        (await phase(import, id, ImportState.completed)).remoteOperation,
        'createPending',
      );
    },
  );
  test('a lost acknowledgement for an additional YouTube song is reconciled before continuing', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final remoteSongs = <String>[];
    final addCalls = <String>[];
    var creates = 0;
    final import = coordinator(
      db,
      (song, _) async => [candidate(song)],
      remote: () => (
        id: 'session',
        create: (_, batch) async {
          expect(batch, hasLength(50));
          creates++;
          remoteSongs.addAll(batch);
          return 'long-remote';
        },
        add: (_, video) async {
          addCalls.add(video);
          remoteSongs.add(video);
          if (addCalls.length == 1) {
            throw const NetworkFailure('Acknowledgement lost');
          }
        },
        read: (_) async => remoteSongs.toList(),
      ),
    );
    final source = fixture(55);
    final id = (await import.createDrafts([source])).single;
    await import.saveSettings(
      id,
      'Linked after recovery',
      const ImportOptions(sync: true),
    );
    await import.start(id);
    await phase(import, id, ImportState.review);
    await expectLater(import.commit(id), throwsA(isA<NetworkFailure>()));
    expect(
      (await phase(import, id, ImportState.review)).remoteOperation,
      'addPending:50',
    );
    expect(await db.select(db.playlists).get(), isEmpty);
    await import.commit(id);
    expect(creates, 1);
    expect(addCalls.length, 5);
    expect(
      remoteSongs,
      source.songs.map((song) => candidate(song).youtubeVideoId),
    );
    expect((await phase(import, id, ImportState.completed)).added, 55);
  });
  test('Spotify account switch removes source metadata and keeps destination tracks', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final template = fixture(2);
    var activeOwner = 'previous owner';
    final import = coordinator(
      db,
      (song, _) async =>
          song.title == template.songs.first.title ? [candidate(song)] : [],
      spotify: () => activeOwner,
    );
    final source = ImportSnapshot(
      key: 'spotify:private',
      name: template.name,
      songs: template.songs,
      spotifyId: 'AAAAAAAAAAAAAAAAAAAAAA',
      owner: activeOwner,
    );
    final id = (await import.createDrafts([source])).single;
    await import.start(id);
    await phase(import, id, ImportState.review);
    await import.commit(id);
    final completed = await phase(import, id, ImportState.completed);
    final playlistId = completed.playlistId!;
    final unavailable = (await import.watchUnavailable(playlistId).first).last;
    activeOwner = 'new owner';
    await expectLater(
      import.replace(unavailable, candidate(unavailable.metadata)),
      throwsA(isA<AuthenticationFailure>()),
    );
    await import.clearOtherSpotifyAccounts(activeOwner);
    expect(await import.watchUnavailable(playlistId).first, isEmpty);
    final record = (await import.watchProvenance(playlistId).first)!;
    expect(record.spotifyId, isNull);
    expect(record.sourceAccount, isNull);
    expect(record.sourceKey, isNot(source.key));
    expect((await db.select(db.playlists).getSingle()).id, playlistId);
    expect(await db.select(db.playlistTracks).get(), hasLength(1));
  });
}
