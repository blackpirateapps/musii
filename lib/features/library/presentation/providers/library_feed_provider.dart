import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/bootstrap/providers.dart';
import '../../../../core/error/failures.dart';
import '../../../youtube_music/domain/youtube_music_account.dart';
import '../../../youtube_music/domain/youtube_music_collection.dart';
import '../../domain/entities/music_entities.dart';
import '../widgets/library_list_controls.dart';
import 'home_feed_provider.dart';

typedef LibraryAccountFeed = (YouTubeMusicAccount, YouTubeMusicCategory);

final libraryAccountFeedProvider = AsyncNotifierProvider.autoDispose
    .family<LibraryAccountFeedNotifier, LibraryAccountPage, LibraryAccountFeed>(
      LibraryAccountFeedNotifier.new,
      retry: (_, _) => null,
    );

class LibraryAccountPage {
  const LibraryAccountPage({
    required this.tracks,
    required this.collections,
    this.nextPage,
    this.loadingMore = false,
    this.pageError,
  });

  final List<Track> tracks;
  final List<YouTubeMusicCollection> collections;
  final String? nextPage;
  final bool loadingMore;
  final Object? pageError;
}

class LibraryAccountFeedNotifier extends AsyncNotifier<LibraryAccountPage> {
  LibraryAccountFeedNotifier(this.feed);

  final LibraryAccountFeed feed;
  final _usedContinuations = <String>{};

  @override
  Future<LibraryAccountPage> build() {
    _usedContinuations.clear();
    return _load(null);
  }

  Future<void> loadMore() async {
    final current = state.asData?.value;
    final nextPage = current?.nextPage;
    if (current == null || nextPage == null || current.loadingMore) return;

    final requestRef = ref;
    state = AsyncData(
      LibraryAccountPage(
        tracks: current.tracks,
        collections: current.collections,
        nextPage: nextPage,
        loadingMore: true,
      ),
    );
    try {
      final result = await _load(nextPage, previous: current);
      if (_isCurrent(requestRef)) state = AsyncData(result);
    } catch (error) {
      if (!_isCurrent(requestRef)) return;
      state = AsyncData(
        LibraryAccountPage(
          tracks: current.tracks,
          collections: current.collections,
          nextPage: nextPage,
          pageError: error,
        ),
      );
    }
  }

  bool _isCurrent(Ref requestRef) =>
      requestRef.mounted &&
      identical(requestRef.read(activeYouTubeMusicAccountProvider), feed.$1);

  Future<LibraryAccountPage> _load(
    String? nextPage, {
    LibraryAccountPage? previous,
  }) async {
    final requestRef = ref;
    final (account, category) = feed;
    final repository = requestRef.read(youtubeMusicRepositoryProvider);
    try {
      final page = await repository.browseLibrary(
        account,
        category,
        nextPage: nextPage,
      );
      if (!_isCurrent(requestRef)) {
        return const LibraryAccountPage(tracks: [], collections: []);
      }
      final tracks = <String, Track>{
        for (final track in previous?.tracks ?? const <Track>[])
          libraryTrackIdentity(track): track,
      };
      final collections = <String, YouTubeMusicCollection>{
        for (final collection
            in previous?.collections ?? const <YouTubeMusicCollection>[])
          collection.browseId: collection,
      };
      for (final section in page.sections) {
        if (category == YouTubeMusicCategory.songs) {
          for (final track in section.tracks) {
            tracks.putIfAbsent(libraryTrackIdentity(track), () => track);
          }
        }
        for (final collection in section.collections) {
          if (collection.category == category) {
            collections.putIfAbsent(collection.browseId, () => collection);
          }
        }
      }
      if (nextPage != null) _usedContinuations.add(nextPage);
      return LibraryAccountPage(
        tracks: List.unmodifiable(tracks.values),
        collections: List.unmodifiable(collections.values),
        nextPage: _usedContinuations.contains(page.nextPage)
            ? null
            : page.nextPage,
      );
    } on AuthenticationFailure {
      // A repository can reject synchronously during provider initialization.
      await Future<void>.value();
      if (_isCurrent(requestRef)) {
        requestRef
            .read(youtubeMusicExpiredAccountProvider.notifier)
            .expire(account);
      }
      rethrow;
    }
  }
}

final savedYouTubeCollectionsProvider = StreamProvider.autoDispose
    .family<List<SavedYouTubeMusicCollection>, YouTubeMusicCategory>(
      (ref, category) => ref
          .watch(youtubeMusicRepositoryProvider)
          .watchSavedCollections(category),
    );

final updateYouTubeCollectionProvider = Provider((ref) {
  return (
    YouTubeMusicCollection collection, {
    required bool saved,
    String? albumPlaylistId,
  }) async {
    final settings = ref.read(settingsRepositoryProvider);
    final enabled = await settings.getYouTubeMusicHistoryEnabled();
    final account = enabled
        ? await ref.read(youtubeMusicAccountProvider.future)
        : null;
    if (account != null &&
        !identical(account, ref.read(activeYouTubeMusicAccountProvider))) {
      throw const AuthenticationFailure(
        'Reconnect YouTube Music to sync your library.',
      );
    }
    try {
      await ref
          .read(youtubeMusicRepositoryProvider)
          .setCollectionSaved(
            collection,
            saved: saved,
            albumPlaylistId: albumPlaylistId,
            syncAccount: account,
          );
    } on AuthenticationFailure {
      if (account != null) {
        ref.read(youtubeMusicExpiredAccountProvider.notifier).expire(account);
      }
      rethrow;
    } finally {
      if (account != null) {
        ref.invalidate(
          libraryAccountFeedProvider((account, collection.category)),
        );
      }
    }
  };
});

List<YouTubeMusicCollection> mergeSavedYouTubeCollections(
  List<SavedYouTubeMusicCollection> saved,
  List<YouTubeMusicCollection> remote,
) => [
  for (final item in saved) item.collection,
  for (final item in remote)
    if (!saved.any((entry) => matchesSavedYouTubeCollection(entry, item))) item,
];

String libraryTrackIdentity(Track track) => track.youtubeVideoId == null
    ? 'drive:${track.id}'
    : 'youtube:${track.youtubeVideoId}';

HomeSource libraryTrackSource(Track track) =>
    track.youtubeVideoId == null ? HomeSource.drive : HomeSource.youtube;

class LibraryAlbum {
  const LibraryAlbum.drive(Album album) : drive = album, youtube = null;
  const LibraryAlbum.youtube(YouTubeMusicCollection album)
    : drive = null,
      youtube = album;

  final Album? drive;
  final YouTubeMusicCollection? youtube;

  HomeSource get source =>
      drive != null ? HomeSource.drive : HomeSource.youtube;
  String get id => drive?.id ?? youtube!.browseId;
  String get identity => '${source.name}:$id';
  String get title => drive?.title ?? youtube!.title;
  String? get artist => drive?.artistName ?? youtube?.subtitle;
  String? get artworkPath => drive?.artworkPath;
  String? get artworkUrl => youtube?.artworkUrl;
}

int compareNewestFirst<T extends Comparable<T>>(T? a, T? b) {
  if (a == null) return b == null ? 0 : 1;
  if (b == null) return -1;
  return b.compareTo(a);
}

List<T> sortLibraryCollection<T>(
  List<T> items, {
  required String query,
  required LibrarySort sort,
  required String Function(T) title,
  required String? Function(T) artist,
  required String Function(T) identity,
  required Iterable<String?> Function(T) searchFields,
  Comparator<T>? compareField,
}) {
  final filtered = filterAndSortLibraryItems(
    items,
    filter: query,
    sort: LibrarySort.libraryOrder,
    name: title,
    searchFields: searchFields,
  );
  if (sort == LibrarySort.libraryOrder) return filtered;

  return List<T>.of(filtered)..sort((a, b) {
    final byField = compareField?.call(a, b) ?? 0;
    if (byField != 0) return byField;
    final byTitle = sort == LibrarySort.nameDescending
        ? compareLibraryNames(title(b), title(a))
        : compareLibraryNames(title(a), title(b));
    if (byTitle != 0) return byTitle;
    final byArtist = compareLibraryNames(artist(a), artist(b));
    return byArtist != 0 ? byArtist : identity(a).compareTo(identity(b));
  });
}

/// Albums have no addition date of their own. Use the newest indexed track
/// belonging to each album, the same addition time used by Drive's recent list.
Map<String, DateTime> driveAlbumAdditionDates(List<Track> tracks) {
  final dates = <String, DateTime>{};
  for (final track in tracks) {
    final albumId = track.albumId;
    final added = track.addedAt;
    if (track.driveFileId == null || albumId == null || added == null) continue;
    final current = dates[albumId];
    if (current == null || added.isAfter(current)) dates[albumId] = added;
  }
  return dates;
}
