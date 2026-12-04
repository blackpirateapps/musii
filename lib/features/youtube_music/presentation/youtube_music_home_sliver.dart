import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/bootstrap/providers.dart';
import '../../../core/constants/app_constants.dart';
import '../../library/domain/entities/music_entities.dart';
import '../../library/presentation/widgets/home_artwork_card.dart';
import '../../library/presentation/widgets/home_sections.dart';
import '../../playback/presentation/widgets/mini_player.dart';
import '../data/youtube_music_repository.dart';
import '../domain/youtube_music_collection.dart';
import 'youtube_music_catalog_widgets.dart';

final _homeCatalogProvider = Provider.autoDispose((ref) {
  final sections = ref.watch(youtubeMusicHomeProvider).value;
  return sections == null ? null : _HomeCatalog(sections);
});

class _HomeCatalog {
  _HomeCatalog(List<YouTubeMusicSection> sections) {
    final songs = <String, Track>{};
    final collections =
        <YouTubeMusicCategory, Map<String, YouTubeMusicCollection>>{};
    for (final section in sections) {
      for (final track in section.tracks) {
        songs.putIfAbsent(track.id, () => track);
      }
      for (final collection in section.collections) {
        collections
            .putIfAbsent(collection.category, () => {})
            .putIfAbsent(collection.browseId, () => collection);
      }
    }
    tracks = songs.values.toList();
    byCategory = collections.map(
      (category, items) => MapEntry(category, items.values.toList()),
    );
  }

  late final List<Track> tracks;
  late final Map<YouTubeMusicCategory, List<YouTubeMusicCollection>> byCategory;

  bool get isEmpty => tracks.isEmpty && byCategory.isEmpty;
}

class YouTubeMusicHomeSliver extends ConsumerWidget {
  const YouTubeMusicHomeSliver({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(youtubeMusicHomeProvider);
    final catalog = ref.watch(_homeCatalogProvider);
    final tracks = catalog?.tracks ?? const [];
    return SliverMainAxisGroup(
      slivers: [
        if (state.hasError)
          SliverToBoxAdapter(
            child: HomeStatus(
              message: 'Could not load YouTube Music discovery',
              action: 'Retry',
              onPressed: () => ref.invalidate(youtubeMusicHomeProvider),
            ),
          )
        else if (state.isLoading && catalog == null)
          const SliverToBoxAdapter(
            child: HomeStatus(
              message: 'Loading YouTube Music discovery…',
              loading: true,
            ),
          )
        else if (catalog?.isEmpty == true)
          const SliverToBoxAdapter(
            child: HomeStatus(message: 'No recommendations available'),
          ),
        for (final category in YouTubeMusicCategory.values)
          if (category == YouTubeMusicCategory.songs
              ? tracks.isNotEmpty
              : catalog?.byCategory[category]?.isNotEmpty == true) ...[
            SliverToBoxAdapter(
              child: HomeSectionHeader(
                title: category.label,
                onSeeAll: () => Navigator.of(context).push(
                  CupertinoPageRoute<void>(
                    builder: (_) => _BrowseCategoryPage(
                      category: category,
                      tracks: tracks,
                      collections: catalog?.byCategory[category] ?? const [],
                    ),
                  ),
                ),
              ),
            ),
            if (category == YouTubeMusicCategory.songs)
              YouTubeMusicTrackSliver.shelf(tracks: tracks)
            else
              SliverToBoxAdapter(
                child: _CollectionShelf(
                  collections: catalog!.byCategory[category]!,
                ),
              ),
          ],
      ],
    );
  }
}

class _CollectionShelf extends StatelessWidget {
  const _CollectionShelf({required this.collections});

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

class _BrowseCategoryPage extends ConsumerWidget {
  const _BrowseCategoryPage({
    required this.category,
    required this.tracks,
    required this.collections,
  });

  final YouTubeMusicCategory category;
  final List<Track> tracks;
  final List<YouTubeMusicCollection> collections;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hasTrack = ref.watch(
      playerStateProvider.select((state) => state.value?.currentTrack != null),
    );
    return CupertinoPageScaffold(
      navigationBar: CupertinoNavigationBar(
        middle: Text(category.label),
        previousPageTitle: 'Home',
      ),
      child: SafeArea(
        bottom: false,
        child: CustomScrollView(
          slivers: [
            if (category == YouTubeMusicCategory.songs)
              YouTubeMusicTrackSliver(tracks: tracks)
            else
              SliverPadding(
                padding: AppSpacing.horizontalMd,
                sliver: YouTubeMusicCollectionSliver(collections: collections),
              ),
            SliverToBoxAdapter(
              child: SizedBox(
                height: MiniPlayer.bottomClearance(context, hasTrack: hasTrack),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
