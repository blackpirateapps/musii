import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/bootstrap/providers.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/error/failures.dart';
import '../../library/domain/entities/music_entities.dart';
import '../../library/presentation/providers/library_feed_provider.dart';
import '../../library/presentation/widgets/empty_state.dart';
import '../../library/presentation/widgets/library_list_controls.dart';
import '../domain/youtube_music_account.dart';
import '../domain/youtube_music_collection.dart';
import 'youtube_music_account_tile.dart';
import 'youtube_music_catalog_widgets.dart';
import '../../library/presentation/widgets/track_selection.dart';

class YouTubeMusicAccountFeedPage extends ConsumerStatefulWidget {
  const YouTubeMusicAccountFeedPage.library({super.key});

  @override
  ConsumerState<YouTubeMusicAccountFeedPage> createState() =>
      _YouTubeMusicAccountFeedPageState();
}

class _YouTubeMusicAccountFeedPageState
    extends ConsumerState<YouTubeMusicAccountFeedPage> {
  YouTubeMusicCategory _category = YouTubeMusicCategory.songs;

  @override
  Widget build(BuildContext context) {
    final account = ref.watch(activeYouTubeMusicAccountProvider);
    return CupertinoPageScaffold(
      navigationBar: const CupertinoNavigationBar(
        middle: Text('YouTube Music Library'),
      ),
      child: SafeArea(
        child: CustomScrollView(
          slivers: [
            if (account == null)
              const SliverToBoxAdapter(child: YouTubeMusicAccountTile())
            else ...[
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: SizedBox(
                    width: double.infinity,
                    child:
                        CupertinoSlidingSegmentedControl<YouTubeMusicCategory>(
                          groupValue: _category,
                          children: {
                            for (final category in YouTubeMusicCategory.values)
                              category: Text(category.label),
                          },
                          onValueChanged: (category) {
                            if (category != null) {
                              setState(() => _category = category);
                            }
                          },
                        ),
                  ),
                ),
              ),
              _AccountFeedSliver(
                key: ValueKey((account, _category)),
                account: account,
                category: _category,
              ),
            ],
            const SliverToBoxAdapter(child: SizedBox(height: 120)),
          ],
        ).withTrackSelection(scopeId: (account, _category)),
      ),
    );
  }
}

class _AccountFeedSliver extends ConsumerStatefulWidget {
  const _AccountFeedSliver({
    required super.key,
    required this.account,
    required this.category,
  });

  final YouTubeMusicAccount account;
  final YouTubeMusicCategory category;

  @override
  ConsumerState<_AccountFeedSliver> createState() => _AccountFeedSliverState();
}

class _AccountFeedSliverState extends ConsumerState<_AccountFeedSliver> {
  String _filter = '';
  LibrarySort _sort = LibrarySort.libraryOrder;

  Future<void> _load() async {
    final provider = libraryAccountFeedProvider((
      widget.account,
      widget.category,
    ));
    if (ref.read(provider).hasError) {
      ref.invalidate(provider);
    } else {
      await ref.read(provider.notifier).loadMore();
    }
  }

  @override
  Widget build(BuildContext context) {
    final feed = ref.watch(
      libraryAccountFeedProvider((widget.account, widget.category)),
    );
    final page = feed.value;
    final error = feed.error ?? page?.pageError;
    final loading = feed.isLoading || page?.loadingMore == true;
    final nextPage = page?.nextPage;
    final category = widget.category;
    final songs = category == YouTubeMusicCategory.songs;
    final saved = songs
        ? const <SavedYouTubeMusicCollection>[]
        : ref.watch(savedYouTubeCollectionsProvider(category)).value ??
              const [];
    final allCollections = mergeSavedYouTubeCollections(
      saved,
      page?.collections ?? [],
    );
    final allTracks = page?.tracks ?? <Track>[];
    final tracks = filterAndSortLibraryItems<Track>(
      allTracks,
      filter: _filter,
      sort: _sort,
      name: (track) => track.title,
      searchFields: (track) => [track.title, track.artistName, track.albumName],
      compare: switch (_sort) {
        LibrarySort.artist => (a, b) => compareLibraryNames(
          a.artistName,
          b.artistName,
        ),
        LibrarySort.album => (a, b) => compareLibraryNames(
          a.albumName,
          b.albumName,
        ),
        _ => null,
      },
    );
    final collections = filterAndSortLibraryItems(
      allCollections,
      filter: _filter,
      sort: _sort,
      name: (collection) => collection.title,
      searchFields: (collection) => [collection.title, collection.subtitle],
    );
    final hasItems = songs ? allTracks.isNotEmpty : allCollections.isNotEmpty;
    final hasMatches = songs ? tracks.isNotEmpty : collections.isNotEmpty;
    return SliverMainAxisGroup(
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            child: LibraryListControls(
              filterHint: 'Filter ${category.label.toLowerCase()}',
              onFilterChanged: (value) => setState(() => _filter = value),
              sort: _sort,
              onSortChanged: (value) => setState(() => _sort = value),
              extraSortOptions: songs
                  ? const [LibrarySort.artist, LibrarySort.album]
                  : const [],
            ),
          ),
        ),
        if (songs)
          YouTubeMusicTrackSliver(tracks: tracks, showPlayButton: true)
        else
          YouTubeMusicCollectionSliver(
            collections: collections,
            account: widget.account,
          ),
        if (hasItems && !hasMatches)
          const SliverToBoxAdapter(
            child: EmptyState(
              icon: CupertinoIcons.search,
              title: 'No matching items',
              subtitle: 'Try a different filter.',
            ),
          ),
        if (loading)
          const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.all(AppSpacing.lg),
              child: Center(child: CupertinoActivityIndicator()),
            ),
          )
        else if (error is AuthenticationFailure)
          const SliverToBoxAdapter(
            child: YouTubeMusicAccountTile(reconnect: true),
          )
        else if (error != null)
          SliverToBoxAdapter(
            child: EmptyState(
              icon: CupertinoIcons.exclamationmark_circle,
              title: 'Could not load YouTube Music',
              subtitle: youtubeMusicErrorMessage(error),
              actionLabel: 'Retry',
              onAction: _load,
            ),
          )
        else if (nextPage != null)
          SliverToBoxAdapter(
            child: CupertinoButton(
              onPressed: _load,
              child: const Text('Load More'),
            ),
          )
        else if (!hasItems)
          SliverToBoxAdapter(
            child: EmptyState(
              icon: CupertinoIcons.music_note_2,
              title:
                  'No ${category.label.toLowerCase()} in your YouTube Music library',
            ),
          ),
      ],
    );
  }
}
