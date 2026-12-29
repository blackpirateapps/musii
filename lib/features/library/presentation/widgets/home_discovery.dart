import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/bootstrap/providers.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../playback/presentation/widgets/mini_player.dart';
import '../../../youtube_music/data/youtube_music_client.dart';
import '../../../youtube_music/data/youtube_music_repository.dart';
import '../../../youtube_music/domain/youtube_music_collection.dart';
import '../../../youtube_music/presentation/youtube_music_catalog_widgets.dart';
import '../../domain/entities/music_entities.dart';
import 'album_artwork.dart';
import 'home_artwork_card.dart';
import 'home_collection_page.dart';
import 'home_sections.dart';
import 'home_surfaces.dart';
import '../../../cache/presentation/track_title.dart';
import 'track_selection.dart';

final _discoveryProvider =
    FutureProvider.family<
      YouTubeMusicDiscoveryPage,
      ({String region, YouTubeDiscoveryFeed feed})
    >(
      (ref, request) => ref
          .watch(youtubeMusicRepositoryProvider)
          .browseHome(request.feed, request.region),
      retry: (_, _) => null,
    );

Future<void> refreshHomeDiscovery(
  WidgetRef ref,
  String region, {
  Iterable<YouTubeDiscoveryFeed> feeds = YouTubeDiscoveryFeed.values,
}) async {
  await Future.wait([
    for (final feed in feeds)
      _refreshDiscoveryFeed(ref, (region: region, feed: feed)),
  ]);
}

Future<void> _refreshDiscoveryFeed(
  WidgetRef ref,
  ({String region, YouTubeDiscoveryFeed feed}) request,
) async {
  final provider = _discoveryProvider(request);
  try {
    final refresh = ref.read(provider).isLoading
        ? ref.read(provider.future)
        : ref.refresh(provider.future);
    await refresh;
  } catch (_) {
    // The feed provider retains its previous result and exposes the error.
  }
}

const _categoryOrder = [
  YouTubeMusicCategory.songs,
  YouTubeMusicCategory.artists,
  YouTubeMusicCategory.albums,
  YouTubeMusicCategory.playlists,
];

const _previewLimit = 3;

class _DiscoveryShelf {
  _DiscoveryShelf({
    required this.category,
    required this.feed,
    required this.region,
  });

  final YouTubeMusicCategory category;
  final YouTubeDiscoveryFeed feed;
  final String region;
  final tracks = <String, Track>{};
  final collections = <String, YouTubeMusicCollection>{};
  final ranks = <String, int>{};
  final continuations = <String>{};

  bool get isChart => feed == YouTubeDiscoveryFeed.charts;
  bool get isEmpty => tracks.isEmpty && collections.isEmpty;
  bool get hasMore =>
      continuations.isNotEmpty ||
      tracks.length + collections.length > _previewLimit;

  String get title => switch ((category, isChart)) {
    (YouTubeMusicCategory.songs, true) => 'Top Songs',
    (YouTubeMusicCategory.artists, true) => 'Top Artists',
    (YouTubeMusicCategory.albums, true) => 'Top Albums',
    (YouTubeMusicCategory.playlists, true) => 'Trending Playlists',
    (YouTubeMusicCategory.songs, false) => 'Songs to Explore',
    (YouTubeMusicCategory.artists, false) => 'Featured Artists',
    (YouTubeMusicCategory.albums, false) => 'Albums to Explore',
    (YouTubeMusicCategory.playlists, false) => 'Featured Playlists',
  };

  void add(YouTubeMusicDiscoveryPage page) {
    for (final shelf in page.shelves) {
      if (category == YouTubeMusicCategory.songs) {
        for (final track in shelf.section.tracks) {
          tracks.putIfAbsent(track.id, () => track);
          if (shelf.ranks[track.youtubeVideoId] case final int rank
              when isChart) {
            ranks.putIfAbsent(track.id, () => rank);
          }
        }
      } else {
        for (final item in shelf.section.collections) {
          if (item.category == category) {
            collections.putIfAbsent(item.browseId, () => item);
          }
        }
      }
    }
  }

  void addInitial(YouTubeMusicDiscoveryPage page) {
    add(page);
    for (final shelf in page.shelves) {
      final matches = category == YouTubeMusicCategory.songs
          ? shelf.section.tracks.isNotEmpty
          : shelf.section.collections.any((item) => item.category == category);
      if (shelf.nextPage case final String token when matches) {
        continuations.add(token);
      }
    }
    if (page.nextPage case final token?) continuations.add(token);
  }
}

class HomeDiscovery extends ConsumerWidget {
  const HomeDiscovery({super.key, required this.region});

  final String region;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final states = {
      for (final feed in YouTubeDiscoveryFeed.values)
        feed: ref.watch(_discoveryProvider((region: region, feed: feed))),
    };
    final shelves = <_DiscoveryShelf>[];
    final failures = states.entries
        .where((entry) => entry.value.hasError && !entry.value.isLoading)
        .map((entry) => entry.key)
        .toList();
    final loading = states.values.any((value) => value.isLoading);
    for (final category in _categoryOrder) {
      for (final entry in states.entries) {
        final page = entry.value.value;
        if (page == null) continue;
        final shelf = _DiscoveryShelf(
          category: category,
          feed: entry.key,
          region: region,
        )..addInitial(page);
        if (!shelf.isEmpty) {
          shelves.add(shelf);
          break;
        }
      }
    }

    if (shelves.isEmpty) {
      return SliverToBoxAdapter(
        child: loading
            ? const _DiscoverySkeleton()
            : failures.isNotEmpty
            ? HomeStatus(
                message: 'Could not load YouTube Music discovery',
                action: 'Retry',
                onPressed: () =>
                    refreshHomeDiscovery(ref, region, feeds: failures),
              )
            : const HomeStatus(message: 'No recommendations available'),
      );
    }

    return SliverMainAxisGroup(
      slivers: [
        SliverToBoxAdapter(
          child: HomeSectionHeader(
            title: shelves.any((shelf) => shelf.isChart)
                ? 'Trending on YouTube Music'
                : 'Discover on YouTube Music',
          ),
        ),
        for (final shelf in shelves) ...[
          SliverToBoxAdapter(
            child: HomeSectionHeader(
              title: shelf.title,
              onSeeAll: shelf.hasMore
                  ? () => Navigator.of(context).push(
                      CupertinoPageRoute<void>(
                        builder: (_) => _DiscoveryCategoryPage(initial: shelf),
                      ),
                    )
                  : null,
            ),
          ),
          if (shelf.category == YouTubeMusicCategory.songs)
            _DiscoverySongs(
              key: ValueKey((shelf.region, shelf.feed)),
              tracks: shelf.tracks.values.toList(),
              ranks: shelf.ranks,
              preview: true,
            )
          else
            SliverToBoxAdapter(
              child: _CollectionShelf(
                key: ValueKey((shelf.region, shelf.category, shelf.feed)),
                collections: shelf.collections.values
                    .take(_previewLimit)
                    .toList(),
              ),
            ),
        ],
        for (final feed in failures)
          SliverToBoxAdapter(
            child: HomeStatus(
              message: switch (feed) {
                YouTubeDiscoveryFeed.charts => 'Could not refresh music charts',
                YouTubeDiscoveryFeed.explore => 'Could not refresh Explore',
                YouTubeDiscoveryFeed.home =>
                  'Could not refresh recommendations',
              },
              action: 'Retry',
              onPressed: () => refreshHomeDiscovery(ref, region, feeds: [feed]),
            ),
          ),
      ],
    );
  }
}

class _DiscoverySkeleton extends StatelessWidget {
  const _DiscoverySkeleton();

  @override
  Widget build(BuildContext context) {
    final color = homeSecondaryColor(context).withValues(alpha: 0.16);
    return Semantics(
      label: 'Loading YouTube Music discovery',
      liveRegion: true,
      child: ExcludeSemantics(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            22,
            AppSpacing.lg,
            0,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Placeholder(width: 218, height: 21, color: color),
              const SizedBox(height: AppSpacing.sm),
              for (var i = 0; i < _previewLimit; i++)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Row(
                    children: [
                      _Placeholder(width: 46, height: 46, color: color),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: _Placeholder(
                            width: 160,
                            height: 15,
                            color: color,
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      _Placeholder(width: 32, height: 32, color: color),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Placeholder extends StatelessWidget {
  const _Placeholder({
    required this.width,
    required this.height,
    required this.color,
  });

  final double width;
  final double height;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: width,
    height: height,
    decoration: BoxDecoration(color: color, borderRadius: AppRadii.smallRadius),
  );
}

class _CollectionShelf extends StatelessWidget {
  const _CollectionShelf({super.key, required this.collections});

  final List<YouTubeMusicCollection> collections;

  @override
  Widget build(BuildContext context) => HomeArtworkShelf(
    itemCount: collections.length,
    itemBuilder: (context, index, width) {
      final collection = collections[index];
      return HomeArtworkCard(
        key: ValueKey(collection.browseId),
        title: collection.title,
        subtitle: collection.subtitle,
        artworkUrl: collection.artworkUrl,
        circularArtwork: collection.category == YouTubeMusicCategory.artists,
        width: width,
        onTap: () => openYouTubeMusicCollection(context, collection),
      );
    },
  );
}

class _DiscoverySongs extends ConsumerStatefulWidget {
  const _DiscoverySongs({
    super.key,
    required this.tracks,
    required this.ranks,
    this.preview = false,
  });

  final List<Track> tracks;
  final Map<String, int> ranks;
  final bool preview;

  @override
  ConsumerState<_DiscoverySongs> createState() => _DiscoverySongsState();
}

class _DiscoverySongsState extends ConsumerState<_DiscoverySongs> {
  int _request = 0;
  String? _pending;
  String? _failed;

  Future<void> _play(int index) async {
    final queue = widget.tracks;
    final track = queue[index];
    final request = ++_request;
    setState(() {
      _pending = track.id;
      _failed = null;
    });
    try {
      await ref.read(youtubeMusicRepositoryProvider).saveTracks(queue);
      if (!mounted || request != _request) return;
      // The audio handler also owns the Jam catalog policy, including enqueue
      // for guests without transport controls and preserving the solo queue.
      await ref
          .read(playbackRepositoryProvider)
          .playTrack(track, queue: queue, queueIndex: index);
    } catch (_) {
      if (mounted && request == _request) setState(() => _failed = track.id);
    } finally {
      if (mounted && request == _request) setState(() => _pending = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final (active, failed) = ref.watch(
      playerStateProvider.select(
        (state) =>
            (state.value?.currentTrack?.id, state.value?.hasLoadError == true),
      ),
    );
    return SliverPadding(
      padding: AppSpacing.horizontalLg,
      sliver: SliverList.builder(
        itemCount: widget.preview
            ? widget.tracks.length.clamp(0, _previewLimit)
            : widget.tracks.length,
        itemBuilder: (context, index) {
          final track = widget.tracks[index];
          final selection = TrackSelectionScope.rowOf(context, track);
          final selecting = selection?.active == true;
          final rank = widget.ranks[track.id];
          final error = _failed == track.id || (active == track.id && failed);
          final pending = _pending == track.id;
          return DecoratedBox(
            key: ValueKey(track.id),
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(
                  color: CupertinoColors.separator.resolveFrom(context),
                ),
              ),
            ),
            child: GestureDetector(
              onLongPress: selection?.toggle,
              child: CupertinoButton(
                minimumSize: const Size.square(48),
                padding: const EdgeInsets.symmetric(vertical: 5),
                onPressed: selecting
                    ? selection!.toggle
                    : pending
                    ? null
                    : () => _play(index),
                child: Semantics(
                  label: [
                    if (selecting)
                      track.title
                    else
                      '${error ? 'Retry' : 'Play'} ${track.title}',
                    ?track.artistName,
                    if (rank != null) 'Rank $rank',
                  ].join(', '),
                  value: pending
                      ? 'Loading'
                      : error
                      ? 'Playback failed'
                      : null,
                  liveRegion: error,
                  selected: selecting ? selection!.selected : null,
                  excludeSemantics: true,
                  child: Row(
                    children: [
                      if (rank != null) ...[
                        ConstrainedBox(
                          constraints: const BoxConstraints(minWidth: 20),
                          child: Text(
                            '$rank',
                            style: TextStyle(
                              color: CupertinoColors.label.resolveFrom(context),
                              fontWeight: FontWeight.w600,
                              fontSize: 14,
                            ),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.xs),
                      ],
                      AlbumArtwork(
                        artworkUrl: track.artworkUrl,
                        title: track.title,
                        artist: track.artistName,
                        size: 50,
                        borderRadius: AppRadii.small,
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            TrackTitle(
                              track: track,
                              maxLines: 2,
                              style: TextStyle(
                                fontSize: 16,
                                color: CupertinoColors.label.resolveFrom(
                                  context,
                                ),
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            if (error || track.artistName != null)
                              Text(
                                error
                                    ? 'Playback failed. Tap to retry.'
                                    : track.artistName!,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 14,
                                  color: homeSecondaryColor(context),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      if (selecting)
                        selection!.indicator
                      else
                        HomePlayIcon(loading: pending),
                      const SizedBox(width: AppSpacing.xxs),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _DiscoveryCategoryPage extends ConsumerStatefulWidget {
  const _DiscoveryCategoryPage({required this.initial});

  final _DiscoveryShelf initial;

  @override
  ConsumerState<_DiscoveryCategoryPage> createState() =>
      _DiscoveryCategoryPageState();
}

class _DiscoveryCategoryPageState
    extends ConsumerState<_DiscoveryCategoryPage> {
  late final _shelf =
      _DiscoveryShelf(
          category: widget.initial.category,
          feed: widget.initial.feed,
          region: widget.initial.region,
        )
        ..tracks.addAll(widget.initial.tracks)
        ..collections.addAll(widget.initial.collections)
        ..ranks.addAll(widget.initial.ranks)
        ..continuations.addAll(widget.initial.continuations);
  final _loaded = <String>{};
  bool _loading = false;
  bool _failed = false;

  Future<void> _load() async {
    final token = _shelf.continuations.firstOrNull;
    if (_loading || token == null) return;
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final page = await ref
          .read(youtubeMusicRepositoryProvider)
          .browseHome(_shelf.feed, _shelf.region, nextPage: token);
      if (!mounted) return;
      setState(() {
        _loaded.add(token);
        _shelf.continuations.remove(token);
        _shelf.addInitial(page);
        _shelf.continuations.removeAll(_loaded);
      });
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Widget get _pagination => SliverToBoxAdapter(
    child: _failed
        ? HomeStatus(
            message:
                'Could not load more ${_shelf.category.label.toLowerCase()}',
            action: 'Retry',
            onPressed: _load,
          )
        : CupertinoButton(
            minimumSize: const Size.square(48),
            onPressed: _loading ? null : _load,
            child: _loading
                ? const CupertinoActivityIndicator()
                : const Text('Load More'),
          ),
  );

  @override
  Widget build(BuildContext context) {
    if (_shelf.category != YouTubeMusicCategory.songs) {
      final collections = _shelf.collections.values.toList();
      return HomeCollectionPage(
        title: _shelf.title,
        slivers: [
          if (_shelf.category == YouTubeMusicCategory.playlists)
            HomePlaylistList(
              playlists: collections,
              onOpen: openYouTubeMusicCollection,
            )
          else
            HomeCollectionGrid(
              collections: collections,
              onOpen: openYouTubeMusicCollection,
            ),
          if (_shelf.continuations.isNotEmpty) _pagination,
        ],
      );
    }
    final hasTrack = ref.watch(
      playerStateProvider.select((state) => state.value?.currentTrack != null),
    );
    return CupertinoPageScaffold(
      navigationBar: CupertinoNavigationBar(middle: Text(_shelf.title)),
      child: SafeArea(
        bottom: false,
        child: CustomScrollView(
          slivers: [
            _DiscoverySongs(
              tracks: _shelf.tracks.values.toList(),
              ranks: _shelf.ranks,
            ),
            if (_shelf.continuations.isNotEmpty) _pagination,
            SliverToBoxAdapter(
              child: SizedBox(
                height: MiniPlayer.bottomClearance(context, hasTrack: hasTrack),
              ),
            ),
          ],
        ).withTrackSelection(),
      ),
    );
  }
}
