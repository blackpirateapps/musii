import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

import '../../../../app/bootstrap/providers.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/error/failures.dart';
import '../../../library/domain/entities/music_entities.dart';
import '../../../library/presentation/widgets/album_artwork.dart';
import '../../../library/presentation/widgets/home_artwork_card.dart';
import '../../../library/presentation/widgets/home_sections.dart';
import '../../../youtube_music/domain/youtube_music_account.dart';
import '../../../youtube_music/domain/youtube_music_collection.dart';
import '../../../youtube_music/domain/youtube_music_explore.dart';
import '../../../youtube_music/presentation/youtube_music_catalog_widgets.dart';
import 'explore_tiles.dart';
import '../../../library/presentation/widgets/track_selection.dart';

typedef _ExploreRequest = ({
  YouTubeExploreFeed feed,
  String region,
  String? params,
  YouTubeMusicAccount? account,
});

final _exploreProvider = FutureProvider.autoDispose
    .family<YouTubeExplorePage<Track>, _ExploreRequest>((ref, request) async {
      try {
        return await ref
            .watch(youtubeMusicRepositoryProvider)
            .browseExplore(
              request.feed,
              request.region,
              params: request.params,
              account: request.account,
            );
      } on AuthenticationFailure {
        await Future<void>.value();
        if (request.account case final YouTubeMusicAccount account
            when ref.mounted) {
          ref.read(youtubeMusicExpiredAccountProvider.notifier).expire(account);
        }
        rethrow;
      }
    }, retry: (_, _) => null);

final _chartRegionProvider = StateProvider<String?>((ref) => null);

YouTubeExploreSection<Track>? _trendingSection(
  List<YouTubeExploreSection<Track>> sections,
) => sections
    .where(
      (section) =>
          section.browseId?.startsWith('VLOLA') == true &&
          section.tracks.any(
            (track) => section.ranks.containsKey(track.youtubeVideoId),
          ),
    )
    .firstOrNull;

class SearchExplore extends ConsumerWidget {
  const SearchExplore({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final country =
        WidgetsBinding.instance.platformDispatcher.locale.countryCode;
    final region = country != null && RegExp(r'^[A-Z]{2}$').hasMatch(country)
        ? country
        : 'US';
    final account = ref.watch(activeYouTubeMusicAccountProvider);
    final restoring = ref.watch(
      youtubeMusicAccountProvider.select((state) => state.isLoading),
    );
    final overviewProvider = _exploreProvider((
      feed: YouTubeExploreFeed.overview,
      region: region,
      params: null,
      account: account,
    ));
    final moodsProvider = _exploreProvider((
      feed: YouTubeExploreFeed.moods,
      region: region,
      params: null,
      account: account,
    ));
    const loading = AsyncLoading<YouTubeExplorePage<Track>>();
    final overview = restoring ? loading : ref.watch(overviewProvider);
    final moods = restoring ? loading : ref.watch(moodsProvider);
    final sections =
        overview.value?.sections ?? const <YouTubeExploreSection<Track>>[];
    final releases = sections
        .where((section) => section.browseId == 'FEmusic_new_releases_albums')
        .firstOrNull;
    final trending = _trendingSection(sections);
    final moodGroups = moods.value?.sections
        .where((section) => section.moods.isNotEmpty)
        .toList();
    final moodPreview = moodGroups != null && moodGroups.isNotEmpty
        ? [
            for (final group in moodGroups.reversed.take(2).toList().reversed)
              ...group.moods.take(3),
          ]
        : sections.expand((section) => section.moods).take(6).toList();

    void open(ExploreDestination destination) =>
        _openExplore(context, destination.title, switch (destination) {
          ExploreDestination.releases => YouTubeExploreFeed.releases,
          ExploreDestination.charts => YouTubeExploreFeed.charts,
          ExploreDestination.moods => YouTubeExploreFeed.moods,
        }, region);

    return SliverMainAxisGroup(
      key: ValueKey(account),
      slivers: [
        const SliverToBoxAdapter(child: HomeSectionHeader(title: 'Explore')),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
            child: ExploreTiles(onOpen: open),
          ),
        ),
        if (releases != null && releases.collections.isNotEmpty) ...[
          SliverToBoxAdapter(
            child: HomeSectionHeader(
              title: 'New Albums & Singles',
              onSeeAll: () => open(ExploreDestination.releases),
            ),
          ),
          _CollectionRail(collections: releases.collections, account: account),
        ] else if (overview.isLoading)
          const _ExploreStatus(loading: true)
        else
          _ExploreStatus(
            message: overview.hasError
                ? 'Could not load new releases and trending songs'
                : 'New albums and singles are currently unavailable',
            onRetry: overview.hasError
                ? () => ref.invalidate(overviewProvider)
                : null,
          ),
        if (moodPreview.isNotEmpty) ...[
          SliverToBoxAdapter(
            child: HomeSectionHeader(
              title: 'Moods & Genres',
              onSeeAll: () => open(ExploreDestination.moods),
            ),
          ),
          _MoodGrid(moods: moodPreview, region: region),
        ] else if (moods.hasError)
          _ExploreStatus(
            message: 'Could not load moods and genres',
            onRetry: () => ref.invalidate(moodsProvider),
          ),
        if (trending != null) ...[
          SliverToBoxAdapter(
            child: HomeSectionHeader(
              title: 'Trending',
              onSeeAll: trending.tracks.length > 5
                  ? () => _openExplore(
                      context,
                      'Trending',
                      YouTubeExploreFeed.overview,
                      region,
                    )
                  : null,
            ),
          ),
          YouTubeMusicTrackSliver(
            tracks: trending.tracks,
            ranks: trending.ranks,
            compact: true,
            visibleIndices: [
              for (var i = 0; i < trending.tracks.length && i < 5; i++) i,
            ],
          ),
        ],
      ],
    );
  }
}

void _openExplore(
  BuildContext context,
  String title,
  YouTubeExploreFeed feed,
  String region, {
  String? params,
}) {
  FocusScope.of(context).unfocus();
  Navigator.of(context).push(
    CupertinoPageRoute<void>(
      builder: (_) => _ExplorePage(
        title: title,
        feed: feed,
        region: region,
        params: params,
      ),
    ),
  );
}

void _openList(BuildContext context, String title, List<Widget> slivers) {
  Navigator.of(context).push(
    CupertinoPageRoute<void>(
      builder: (_) => _ExploreScaffold(title: title, slivers: slivers),
    ),
  );
}

class _ExploreScaffold extends StatelessWidget {
  const _ExploreScaffold({
    required this.title,
    required this.slivers,
    this.selectionId,
  });

  final String title;
  final List<Widget> slivers;
  final Object? selectionId;

  @override
  Widget build(BuildContext context) => CupertinoPageScaffold(
    child: CustomScrollView(
      physics: const BouncingScrollPhysics(
        parent: AlwaysScrollableScrollPhysics(),
      ),
      slivers: [
        CupertinoSliverNavigationBar(
          largeTitle: Text(title),
          alwaysShowMiddle: false,
          border: null,
        ),
        ...slivers,
        const SliverToBoxAdapter(child: SizedBox(height: AppSpacing.xl)),
      ],
    ).withTrackSelection(scopeId: selectionId),
  );
}

const _fallbackRegions = <YouTubeChartRegion>[
  (code: 'ZZ', name: 'Global'),
  (code: 'IN', name: 'India'),
  (code: 'US', name: 'United States'),
];

class _ExplorePage extends ConsumerStatefulWidget {
  const _ExplorePage({
    required this.title,
    required this.feed,
    required this.region,
    this.params,
  });

  final String title;
  final YouTubeExploreFeed feed;
  final String region;
  final String? params;

  @override
  ConsumerState<_ExplorePage> createState() => _ExplorePageState();
}

class _ExplorePageState extends ConsumerState<_ExplorePage> {
  List<YouTubeChartRegion> _knownRegions = _fallbackRegions;

  Future<void> _selectRegion(
    List<YouTubeChartRegion> regions,
    String selected,
  ) async {
    final code = await showCupertinoSheet<String>(
      context: context,
      topGap: 0.17,
      showDragHandle: true,
      scrollableBuilder: (_, controller) => _RegionPicker(
        regions: regions,
        selected: selected,
        scrollController: controller,
      ),
    );
    if (!mounted || code == null || code == selected) return;
    setState(() => _knownRegions = regions);
    ref.read(_chartRegionProvider.notifier).state = code;
  }

  @override
  Widget build(BuildContext context) {
    final charts = widget.feed == YouTubeExploreFeed.charts;
    final region =
        (charts ? ref.watch(_chartRegionProvider) : null) ?? widget.region;
    final account = charts
        ? null
        : ref.watch(activeYouTubeMusicAccountProvider);
    final provider = _exploreProvider((
      feed: widget.feed,
      region: region,
      params: widget.params,
      account: account,
    ));
    final state = ref.watch(provider);
    final page = state.value;
    final available = page?.sections ?? const <YouTubeExploreSection<Track>>[];
    final sections = widget.feed == YouTubeExploreFeed.overview
        ? [?_trendingSection(available)]
        : available;
    final regions = page != null && page.regions.isNotEmpty
        ? page.regions
        : _knownRegions;
    final selected = regions.where((item) => item.code == region).firstOrNull;
    // YouTube may select its default when the device country has no chart.
    final displayRegion = selected ?? page?.regions.firstOrNull;
    final regionName = displayRegion?.name ?? region;

    return _ExploreScaffold(
      title: widget.title,
      selectionId: (region, account),
      slivers: [
        if (charts)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 6, 20, 7),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: CupertinoButton(
                  color: CupertinoColors.tertiarySystemFill.resolveFrom(
                    context,
                  ),
                  borderRadius: BorderRadius.circular(AppRadii.circular),
                  minimumSize: const Size.square(44),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 9,
                  ),
                  onPressed: () =>
                      _selectRegion(regions, displayRegion?.code ?? region),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Semantics(
                        label: 'Chart region',
                        child: const Icon(CupertinoIcons.globe, size: 19),
                      ),
                      const SizedBox(width: 8),
                      Flexible(child: Text(regionName)),
                      const SizedBox(width: 8),
                      const Icon(CupertinoIcons.chevron_down, size: 12),
                    ],
                  ),
                ),
              ),
            ),
          ),
        if (sections.isEmpty)
          _ExploreStatus(
            loading: state.isLoading,
            message: state.isLoading
                ? null
                : state.hasError
                ? 'Could not load ${widget.title}'
                : 'No items available',
            onRetry: state.hasError ? () => ref.invalidate(provider) : null,
          )
        else
          SliverMainAxisGroup(
            key: ValueKey((region, account)),
            slivers: [
              for (final section in sections)
                ..._sectionSlivers(context, section, account, region),
            ],
          ),
      ],
    );
  }

  List<Widget> _sectionSlivers(
    BuildContext context,
    YouTubeExploreSection<Track> section,
    YouTubeMusicAccount? account,
    String region,
  ) {
    final collections = section.collections;
    final artists =
        widget.feed == YouTubeExploreFeed.charts &&
        collections.isNotEmpty &&
        collections.every(
          (item) => item.category == YouTubeMusicCategory.artists,
        );
    final title = widget.feed == YouTubeExploreFeed.overview
        ? ''
        : section.title.isNotEmpty
        ? section.title
        : widget.feed == YouTubeExploreFeed.releases
        ? 'Featured'
        : '';
    if (collections.isEmpty &&
        section.tracks.isEmpty &&
        section.moods.isEmpty) {
      return const [];
    }
    return [
      if (title.isNotEmpty)
        SliverToBoxAdapter(
          child: HomeSectionHeader(
            title: title,
            onSeeAll: artists && collections.length > 8
                ? () => _openList(context, title, [
                    _ChartArtists(artists: collections, ranks: section.ranks),
                  ])
                : null,
          ),
        ),
      if (section.moods.isNotEmpty)
        _MoodGrid(moods: section.moods, region: region),
      if (artists)
        _ChartArtists(
          artists: collections.take(8).toList(),
          ranks: section.ranks,
        )
      else if (collections.isNotEmpty)
        _CollectionRail(collections: collections, account: account),
      if (section.tracks.isNotEmpty)
        if (widget.feed == YouTubeExploreFeed.releases)
          YouTubeMusicTrackSliver.shelf(tracks: section.tracks)
        else
          YouTubeMusicTrackSliver(
            tracks: section.tracks,
            ranks: section.ranks,
            compact: true,
          ),
    ];
  }
}

class _CollectionRail extends StatelessWidget {
  const _CollectionRail({required this.collections, required this.account});

  final List<YouTubeMusicCollection> collections;
  final YouTubeMusicAccount? account;

  @override
  Widget build(BuildContext context) => SliverToBoxAdapter(
    child: HomeArtworkShelf(
      itemCount: collections.length,
      itemBuilder: (context, index, width) {
        final item = collections[index];
        return HomeArtworkCard(
          key: ValueKey(item.browseId),
          title: item.title,
          subtitle: item.subtitle,
          artworkUrl: item.artworkUrl,
          circularArtwork: item.category == YouTubeMusicCategory.artists,
          width: width,
          onTap: () =>
              openYouTubeMusicCollection(context, item, account: account),
        );
      },
    ),
  );
}

class _ChartArtists extends StatelessWidget {
  const _ChartArtists({required this.artists, required this.ranks});

  final List<YouTubeMusicCollection> artists;
  final Map<String, int> ranks;

  @override
  Widget build(BuildContext context) => SliverPadding(
    padding: AppSpacing.horizontalLg,
    sliver: SliverList.builder(
      itemCount: artists.length,
      itemBuilder: (context, index) {
        final item = artists[index];
        final rank = ranks[item.browseId];
        return DecoratedBox(
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: CupertinoColors.separator.resolveFrom(context),
                width: 0.5,
              ),
            ),
          ),
          child: CupertinoButton(
            padding: const EdgeInsets.symmetric(vertical: 7),
            onPressed: () => openYouTubeMusicCollection(context, item),
            child: Row(
              children: [
                if (rank != null)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(end: 12),
                    child: Semantics(
                      label: 'Rank $rank',
                      excludeSemantics: true,
                      child: Text(
                        '$rank',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: CupertinoColors.secondaryLabel.resolveFrom(
                            context,
                          ),
                        ),
                      ),
                    ),
                  ),
                ExcludeSemantics(
                  child: AlbumArtwork(
                    artworkUrl: item.artworkUrl,
                    title: item.title,
                    size: 48,
                    borderRadius: 24,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.title,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: CupertinoColors.label.resolveFrom(context),
                        ),
                      ),
                      if (item.subtitle case final String subtitle)
                        Text(
                          subtitle,
                          style: TextStyle(
                            fontSize: 13,
                            color: CupertinoColors.secondaryLabel.resolveFrom(
                              context,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                const CupertinoListTileChevron(),
              ],
            ),
          ),
        );
      },
    ),
  );
}

class _MoodGrid extends StatelessWidget {
  const _MoodGrid({required this.moods, required this.region});

  final List<YouTubeMood> moods;
  final String region;

  @override
  Widget build(BuildContext context) => SliverToBoxAdapter(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(20, 6, 20, 12),
      child: LayoutBuilder(
        builder: (context, constraints) {
          const gap = 8.0;
          final minimum = MediaQuery.textScalerOf(context).scale(144);
          final columns = ((constraints.maxWidth + gap) / (minimum + gap))
              .floor()
              .clamp(1, 4);
          final width = (constraints.maxWidth - (columns - 1) * gap) / columns;

          return Wrap(
            spacing: gap,
            runSpacing: gap,
            children: [
              for (final mood in moods)
                SizedBox(
                  width: width,
                  child: _MoodButton(
                    mood: mood,
                    onPressed: () => _openExplore(
                      context,
                      mood.title,
                      YouTubeExploreFeed.mood,
                      region,
                      params: mood.params,
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    ),
  );
}

class _MoodButton extends StatelessWidget {
  const _MoodButton({required this.mood, required this.onPressed});

  final YouTubeMood mood;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    const accents = [
      CupertinoColors.systemPink,
      CupertinoColors.systemIndigo,
      CupertinoColors.systemTeal,
      CupertinoColors.systemPurple,
    ];
    final accent =
        accents[mood.title.codeUnits.fold(0, (sum, code) => sum + code) %
                accents.length]
            .resolveFrom(context);
    return CupertinoButton(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      minimumSize: const Size(44, 56),
      borderRadius: AppRadii.cardRadius,
      color: CupertinoColors.tertiarySystemFill.resolveFrom(context),
      onPressed: onPressed,
      child: Row(
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(9),
            ),
            child: Icon(CupertinoIcons.music_note_2, size: 15, color: accent),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              mood.title,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: CupertinoColors.label.resolveFrom(context),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RegionPicker extends StatefulWidget {
  const _RegionPicker({
    required this.regions,
    required this.selected,
    required this.scrollController,
  });

  final List<YouTubeChartRegion> regions;
  final String selected;
  final ScrollController scrollController;

  @override
  State<_RegionPicker> createState() => _RegionPickerState();
}

class _RegionPickerState extends State<_RegionPicker> {
  var _query = '';

  @override
  Widget build(BuildContext context) {
    final matches = widget.regions
        .where((region) => region.name.toLowerCase().contains(_query))
        .toList();
    return CupertinoPageScaffold(
      navigationBar: CupertinoNavigationBar(
        middle: const Text('Chart Region'),
        automaticallyImplyLeading: false,
        trailing: CupertinoButton(
          padding: EdgeInsets.zero,
          onPressed: () => Navigator.pop(context),
          child: const Text('Done'),
        ),
      ),
      child: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: AppSpacing.edgeInsetsSm,
              child: CupertinoSearchTextField(
                placeholder: 'Find a region',
                onChanged: (query) =>
                    setState(() => _query = query.trim().toLowerCase()),
              ),
            ),
            Expanded(
              child: matches.isEmpty
                  ? const Center(child: Text('No matching regions'))
                  : ListView.builder(
                      controller: widget.scrollController,
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      itemCount: matches.length,
                      itemBuilder: (context, index) {
                        final region = matches[index];
                        return CupertinoListTile(
                          title: Text(region.name),
                          trailing: region.code == widget.selected
                              ? const Icon(CupertinoIcons.check_mark, size: 18)
                              : null,
                          onTap: () => Navigator.pop(context, region.code),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ExploreStatus extends StatelessWidget {
  const _ExploreStatus({this.loading = false, this.message, this.onRetry});

  final bool loading;
  final String? message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => SliverToBoxAdapter(
    child: HomeStatus(
      loading: loading,
      message: message ?? 'Loading Explore',
      action: onRetry == null ? null : 'Retry',
      onPressed: onRetry,
    ),
  );
}
