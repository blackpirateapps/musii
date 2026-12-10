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

class YouTubeMusicAccountFeedPage extends ConsumerStatefulWidget {
  const YouTubeMusicAccountFeedPage.library({super.key}) : mixes = false;
  const YouTubeMusicAccountFeedPage.mixes({super.key}) : mixes = true;

  final bool mixes;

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
      navigationBar: CupertinoNavigationBar(
        middle: Text(widget.mixes ? 'Mixes for You' : 'YouTube Music Library'),
      ),
      child: SafeArea(
        child: CustomScrollView(
          slivers: [
            if (account == null)
              const SliverToBoxAdapter(child: YouTubeMusicAccountTile())
            else ...[
              if (!widget.mixes)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: SizedBox(
                      width: double.infinity,
                      child:
                          CupertinoSlidingSegmentedControl<
                            YouTubeMusicCategory
                          >(
                            groupValue: _category,
                            children: {
                              for (final category
                                  in YouTubeMusicCategory.values)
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
                mixes: widget.mixes,
              ),
            ],
            const SliverToBoxAdapter(child: SizedBox(height: 120)),
          ],
        ),
      ),
    );
  }
}

class _AccountFeedSliver extends ConsumerStatefulWidget {
  const _AccountFeedSliver({
    required super.key,
    required this.account,
    required this.category,
    required this.mixes,
  });

  final YouTubeMusicAccount account;
  final YouTubeMusicCategory category;
  final bool mixes;

  @override
  ConsumerState<_AccountFeedSliver> createState() => _AccountFeedSliverState();
}

class _AccountFeedSliverState extends ConsumerState<_AccountFeedSliver> {
  final _tracks = <String, Track>{};
  final _collections = <String, YouTubeMusicCollection>{};
  final _usedContinuations = <String>{};
  String? _nextPage;
  Object? _error;
  bool _loading = false;
  String _filter = '';
  LibrarySort _sort = LibrarySort.libraryOrder;

  @override
  void initState() {
    super.initState();
    if (widget.mixes) _load();
  }

  Future<void> _load() async {
    if (!widget.mixes) {
      final provider = libraryAccountFeedProvider((
        widget.account,
        widget.category,
      ));
      if (ref.read(provider).hasError) {
        ref.invalidate(provider);
      } else {
        await ref.read(provider.notifier).loadMore();
      }
      return;
    }
    if (_loading) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    final nextPage = _nextPage;
    try {
      final repository = ref.read(youtubeMusicRepositoryProvider);
      final page = await repository.browseMixes(
        widget.account,
        nextPage: nextPage,
      );
      if (!mounted) return;
      setState(() {
        for (final section in page.sections) {
          for (final track in section.tracks) {
            _tracks.putIfAbsent(track.id, () => track);
          }
          for (final collection in section.collections) {
            _collections.putIfAbsent(collection.browseId, () => collection);
          }
        }
        if (nextPage != null) _usedContinuations.add(nextPage);
        _nextPage = _usedContinuations.contains(page.nextPage)
            ? null
            : page.nextPage;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      if (error is AuthenticationFailure) {
        ref
            .read(youtubeMusicExpiredAccountProvider.notifier)
            .expire(widget.account);
      }
      setState(() {
        _error = error;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final feed = widget.mixes
        ? null
        : ref.watch(
            libraryAccountFeedProvider((widget.account, widget.category)),
          );
    final page = feed?.value;
    final error = widget.mixes ? _error : feed?.error ?? page?.pageError;
    final loading = widget.mixes
        ? _loading
        : feed!.isLoading || page?.loadingMore == true;
    final nextPage = widget.mixes ? _nextPage : page?.nextPage;
    final category = widget.mixes
        ? YouTubeMusicCategory.playlists
        : widget.category;
    final songs = category == YouTubeMusicCategory.songs;
    final saved = widget.mixes || songs
        ? const <SavedYouTubeMusicCollection>[]
        : ref.watch(savedYouTubeCollectionsProvider(category)).value ??
              const [];
    final allCollections = widget.mixes
        ? _collections.values
              .where((item) => item.category == category)
              .toList()
        : mergeSavedYouTubeCollections(saved, page?.collections ?? []);
    final allTracks = widget.mixes
        ? _tracks.values.toList()
        : page?.tracks ?? <Track>[];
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
        if (!widget.mixes)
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
              title: widget.mixes
                  ? 'No mixes available'
                  : 'No ${category.label.toLowerCase()} in your YouTube Music library',
            ),
          ),
      ],
    );
  }
}
