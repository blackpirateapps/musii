import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/bootstrap/providers.dart';
import '../../../core/database/app_database.dart';
import '../../../core/error/failures.dart';
import '../../library/domain/entities/music_entities.dart';
import '../../search/data/repositories/search_repository_impl.dart';
import '../../youtube_music/domain/youtube_music_link.dart';
import '../data/file_playlist_source.dart';
import '../data/playlist_import_coordinator.dart';
import '../data/spotify_playlist_source.dart';
import '../domain/playlist_import.dart';

final playlistFileSourceProvider = Provider((ref) => FilePlaylistSource());
final playlistFilePickerProvider = Provider((ref) => FilePlaylistSource.pick);
final spotifyPlaylistSourceProvider = Provider((ref) {
  final source = SpotifyPlaylistSource();
  ref.onDispose(source.dispose);
  return source;
});
final spotifyImportOwnerProvider =
    NotifierProvider<SpotifyImportOwner, String?>(SpotifyImportOwner.new);

class SpotifyImportOwner extends Notifier<String?> {
  @override
  String? build() => null;

  Future<void> connect() async {
    final source = ref.read(spotifyPlaylistSourceProvider);
    try {
      await source.connect();
      if (!ref.mounted) return;
      if (source.owner case final owner?) {
        await ref.read(playlistImportProvider).clearOtherSpotifyAccounts(owner);
      }
      if (ref.mounted) state = source.owner;
    } catch (_) {
      if (ref.mounted) state = source.owner;
      rethrow;
    }
  }

  Future<void> disconnect() async {
    final source = ref.read(spotifyPlaylistSourceProvider);
    final owner = source.owner ?? state;
    source.disconnect();
    state = null;
    await ref.read(playlistImportProvider).disconnectSpotify(owner);
  }
}

final playlistImportProvider = Provider<PlaylistImportCoordinator>((ref) {
  final database = ref.watch(appDatabaseProvider);
  final youtube = ref.watch(youtubeMusicRepositoryProvider);
  final spotify = ref.watch(spotifyPlaylistSourceProvider);
  final search = SearchRepositoryImpl(
    database: database,
    fileSystem: ref.watch(appFileSystemProvider),
  );
  String? driveScope() {
    final user = ref.read(currentUserProvider).value;
    return user == null ? null : 'source_gdrive_${user.id}';
  }

  Future<Track?> eligible(Track track) async {
    final video = track.youtubeVideoId;
    if (video != null) return isYouTubeVideoId(video) ? track : null;
    final scope = driveScope();
    if (scope == null || track.driveFileId == null) return null;
    final membership = database.trackSources;
    final tracks = database.tracks;
    final row =
        await (database.select(tracks).join([
              innerJoin(membership, membership.trackId.equalsExp(tracks.id)),
            ])..where(
              tracks.id.equals(track.id) &
                  tracks.driveFileId.equals(track.driveFileId!) &
                  membership.sourceId.equals(scope),
            ))
            .getSingleOrNull();
    if (scope != driveScope() || row == null) return null;
    final indexed = row.readTable(tracks);
    return track.copyWith(artworkPath: indexed.artworkPath);
  }

  final coordinator = PlaylistImportCoordinator(
    database: database,
    youtubeSearch: (song, query) async {
      Future<List<Track>> lookup(String text) async {
        final result = await youtube.searchSongs(
          text,
          resolveAlbumNames: false,
          importEligibleOnly: true,
        );
        return result.tracks.take(20).toList();
      }

      final tracks = await lookup(query.isEmpty ? song.query : query);
      if (tracks.isNotEmpty || query.isNotEmpty) return tracks;
      final alternate = [
        normalizeImportText(song.title),
        normalizeImportText(song.artists.split(',').first),
      ].where((part) => part.isNotEmpty).join(' ');
      if (alternate == song.query.toLowerCase()) return tracks;
      return lookup(alternate);
    },
    driveSearch: (song, query) async {
      final scope = driveScope();
      if (scope == null) return [];
      final matches = await search.searchIndexedDriveSongs(
        query.isEmpty ? song.title : query,
        sourceId: scope,
      );
      if (scope != driveScope()) {
        throw const AuthenticationFailure(
          'The Google Drive account changed. Retry the lookup.',
        );
      }
      return matches;
    },
    eligible: eligible,
    saveYouTube: (tracks) => youtube.saveTracks(tracks, preserveExisting: true),
    spotifyOwner: () => spotify.owner,
    driveScope: driveScope,
    remoteSession: () {
      final account = ref.read(activeYouTubeMusicAccountProvider);
      final id = account?.sessionId;
      if (account == null || id == null) return null;
      final accounts = ref.read(youtubeMusicAccountRepositoryProvider);
      final client = ref.read(youtubeMusicClientProvider);
      String cookie() {
        if (!identical(account, ref.read(activeYouTubeMusicAccountProvider))) {
          throw const AuthenticationFailure(
            'The YouTube Music account changed.',
          );
        }
        return accounts.cookieFor(account);
      }

      return (
        id: id,
        create: (name, videos) => client.createPrivatePlaylist(
          name,
          cookie: cookie(),
          videoIds: videos,
        ),
        add: (playlistId, videoId) =>
            client.addToPlaylist(playlistId, videoId, cookie: cookie()),
        read: (playlistId) async {
          final videos = <String>[];
          final seen = <String>{};
          String? next;
          do {
            final page = await client.getCollection(
              'VL$playlistId',
              cookie: cookie(),
              nextPage: next,
            );
            for (final section in page.sections) {
              videos.addAll(section.tracks.map((track) => track.videoId));
            }
            next = page.nextPage;
            if (next != null && (!seen.add(next) || seen.length > 150)) {
              throw const NetworkFailure(
                'YouTube Music could not verify the saved playlist.',
              );
            }
          } while (next != null);
          cookie();
          return videos;
        },
      );
    },
  );
  ref.onDispose(coordinator.dispose);
  return coordinator;
});

final importJobsProvider = StreamProvider.autoDispose(
  (ref) => ref.watch(playlistImportProvider).watchJobs(),
);
final importJobProvider = StreamProvider.autoDispose
    .family<ImportJobRow?, String>(
      (ref, id) => ref.watch(playlistImportProvider).watchJob(id),
    );
final importEntriesProvider = StreamProvider.autoDispose
    .family<List<ImportEntryRow>, String>(
      (ref, id) => ref.watch(playlistImportProvider).watchEntries(id),
    );
final unavailablePlaylistProvider = StreamProvider.autoDispose
    .family<List<UnavailablePlaylistRow>, String>(
      (ref, id) => ref.watch(playlistImportProvider).watchUnavailable(id),
    );
final importedProvenanceProvider = StreamProvider.autoDispose
    .family<ImportJobRow?, String>(
      (ref, id) => ref.watch(playlistImportProvider).watchProvenance(id),
    );

final spotifyPlaylistForDestinationProvider = Provider.autoDispose
    .family<String?, String>((ref, id) {
      final owner = ref.watch(spotifyImportOwnerProvider);
      final job = ref.watch(importedProvenanceProvider(id)).value;
      return owner != null && job?.sourceAccount == owner
          ? job?.spotifyId
          : null;
    });

final importDriveMembershipProvider = StreamProvider.autoDispose<Set<String>>((
  ref,
) {
  final user = ref.watch(currentUserProvider).value;
  if (user == null) return Stream.value(const <String>{});
  final database = ref.watch(appDatabaseProvider);
  return (database.select(database.trackSources)
        ..where((row) => row.sourceId.equals('source_gdrive_${user.id}')))
      .watch()
      .map((rows) => rows.map((row) => row.trackId).toSet());
});
