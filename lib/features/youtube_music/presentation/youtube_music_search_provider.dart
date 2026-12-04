import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/bootstrap/providers.dart';
import '../../library/domain/entities/music_entities.dart';
import '../data/youtube_music_repository.dart';
import '../domain/youtube_music_collection.dart';

typedef YouTubeMusicSearch = (String, YouTubeMusicCategory);

final youtubeMusicSearchProvider = AsyncNotifierProvider.autoDispose
    .family<
      YouTubeMusicSearchNotifier,
      YouTubeMusicSearchResults,
      YouTubeMusicSearch
    >(YouTubeMusicSearchNotifier.new, retry: (_, _) => null);

class YouTubeMusicSearchResults {
  const YouTubeMusicSearchResults({
    this.tracks = const [],
    this.collections = const [],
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

class YouTubeMusicSearchNotifier
    extends AsyncNotifier<YouTubeMusicSearchResults> {
  YouTubeMusicSearchNotifier(this.search);

  final YouTubeMusicSearch search;
  final _usedContinuations = <String>{};

  @override
  Future<YouTubeMusicSearchResults> build() {
    _usedContinuations.clear();
    return _load(ref.watch(youtubeMusicRepositoryProvider), null);
  }

  Future<void> loadMore() async {
    final current = state.asData?.value;
    final nextPage = current?.nextPage;
    if (current == null || nextPage == null || current.loadingMore) return;

    final requestRef = ref;
    state = AsyncData(
      YouTubeMusicSearchResults(
        tracks: current.tracks,
        collections: current.collections,
        nextPage: nextPage,
        loadingMore: true,
      ),
    );
    try {
      final result = await _load(
        requestRef.read(youtubeMusicRepositoryProvider),
        nextPage,
        previous: current,
      );
      if (!requestRef.mounted) return;
      _usedContinuations.add(nextPage);
      state = AsyncData(
        YouTubeMusicSearchResults(
          tracks: result.tracks,
          collections: result.collections,
          nextPage: _usedContinuations.contains(result.nextPage)
              ? null
              : result.nextPage,
        ),
      );
    } catch (error) {
      if (!requestRef.mounted) return;
      state = AsyncData(
        YouTubeMusicSearchResults(
          tracks: current.tracks,
          collections: current.collections,
          nextPage: nextPage,
          pageError: error,
        ),
      );
    }
  }

  Future<YouTubeMusicSearchResults> _load(
    YouTubeMusicRepository repository,
    String? nextPage, {
    YouTubeMusicSearchResults? previous,
  }) async {
    final (query, category) = search;
    if (category == YouTubeMusicCategory.songs) {
      final page = await repository.searchSongs(query, nextPage: nextPage);
      final tracks = <String, Track>{
        for (final track in previous?.tracks ?? const <Track>[])
          track.id: track,
      };
      for (final track in page.tracks) {
        tracks.putIfAbsent(track.id, () => track);
      }
      return YouTubeMusicSearchResults(
        tracks: List.unmodifiable(tracks.values),
        nextPage: page.nextPage,
      );
    }

    final page = await repository.searchCollections(
      query,
      category,
      nextPage: nextPage,
    );
    final collections = <String, YouTubeMusicCollection>{
      for (final item
          in previous?.collections ?? const <YouTubeMusicCollection>[])
        item.browseId: item,
    };
    for (final item in page.collections) {
      if (item.category == category) {
        collections.putIfAbsent(item.browseId, () => item);
      }
    }
    return YouTubeMusicSearchResults(
      collections: List.unmodifiable(collections.values),
      nextPage: page.nextPage,
    );
  }
}
