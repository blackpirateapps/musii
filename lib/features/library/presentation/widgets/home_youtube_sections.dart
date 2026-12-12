import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/bootstrap/providers.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../youtube_music/domain/youtube_music_account.dart';
import '../../../youtube_music/domain/youtube_music_collection.dart';
import '../../../youtube_music/presentation/youtube_home_playlists_page.dart';
import '../../../youtube_music/presentation/youtube_music_account_feed_page.dart';
import '../../../youtube_music/presentation/youtube_music_account_tile.dart';
import '../../../youtube_music/presentation/youtube_music_catalog_widgets.dart';
import 'album_artwork.dart';
import 'home_artwork_card.dart';
import 'home_sections.dart';
import 'home_surfaces.dart';

class HomeYouTubeAccount extends ConsumerWidget {
  const HomeYouTubeAccount({super.key, required this.showLibrary});

  final bool showLibrary;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(youtubeMusicAccountProvider);
    final signedIn = ref.watch(activeYouTubeMusicAccountProvider) != null;
    if (!signedIn) {
      return state.isLoading
          ? const SizedBox.shrink()
          : const YouTubeMusicAccountTile(homeSetup: true);
    }
    if (!showLibrary) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.sm,
        AppSpacing.lg,
        0,
      ),
      child: HomeSurface(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final scale = MediaQuery.textScalerOf(context).scale(14);
            const account = YouTubeMusicAccountTile(showStatus: true);
            final library = CupertinoButton(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
              onPressed: () => Navigator.of(context).push(
                CupertinoPageRoute<void>(
                  builder: (_) => const YouTubeMusicAccountFeedPage.library(),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      'Your Library',
                      style: TextStyle(
                        fontSize: 14,
                        color: homeActionColor(context),
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xxs),
                  Icon(
                    CupertinoIcons.chevron_right,
                    size: 12,
                    color: homeActionColor(context),
                  ),
                ],
              ),
            );
            if (constraints.maxWidth < scale * 16 + 44) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  account,
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: library,
                  ),
                ],
              );
            }
            return Row(
              children: [
                const Expanded(child: account),
                library,
              ],
            );
          },
        ),
      ),
    );
  }
}

class HomeYouTubeMixes extends ConsumerWidget {
  const HomeYouTubeMixes({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final account = ref.watch(activeYouTubeMusicAccountProvider);
    if (account == null) {
      return const SliverToBoxAdapter(child: SizedBox.shrink());
    }

    final provider = youtubeMusicMixesProvider(account);
    final mixes = ref.watch(provider);
    final page = mixes.value;
    final collections = youtubeMusicPlaylists(
      page?.sections.expand((section) => section.collections) ?? const [],
    );
    final preview = collections.take(youtubeMusicMixPreviewLimit).toList();
    if (preview.isEmpty && page?.nextPage == null) {
      return SliverToBoxAdapter(
        child: mixes.hasError && !mixes.isLoading
            ? HomeStatus(
                message: 'Could not load mixes',
                action: 'Retry',
                onPressed: () => ref.invalidate(provider),
              )
            : const SizedBox.shrink(),
      );
    }

    return SliverMainAxisGroup(
      slivers: [
        SliverToBoxAdapter(
          child: HomeSectionHeader(
            title: 'Mixes for You',
            onSeeAll: () => Navigator.of(context).push(
              CupertinoPageRoute<void>(
                builder: (_) => YouTubeHomePlaylistsPage.mixes(
                  account: account,
                  initial: collections,
                  nextPage: page?.nextPage,
                ),
              ),
            ),
          ),
        ),
        if (mixes.hasError)
          SliverToBoxAdapter(
            child: HomeStatus(
              message: 'Could not load mixes',
              action: 'Retry',
              onPressed: () => ref.invalidate(provider),
            ),
          ),
        if (preview.isNotEmpty)
          SliverToBoxAdapter(
            child: Padding(
              padding: AppSpacing.horizontalLg,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  const gap = AppSpacing.xs;
                  final minimumTileWidth =
                      72 + MediaQuery.textScalerOf(context).scale(16) * 4;
                  final columns =
                      constraints.maxWidth >= minimumTileWidth * 2 + gap
                      ? 2
                      : 1;
                  final width =
                      (constraints.maxWidth - gap * (columns - 1)) / columns;
                  return Wrap(
                    key: ObjectKey(account),
                    spacing: gap,
                    runSpacing: gap,
                    children: [
                      for (final mix in preview)
                        SizedBox(
                          width: width,
                          child: _CompactMix(collection: mix, account: account),
                        ),
                    ],
                  );
                },
              ),
            ),
          ),
      ],
    );
  }
}

class _CompactMix extends StatelessWidget {
  const _CompactMix({required this.collection, required this.account});

  final YouTubeMusicCollection collection;
  final YouTubeMusicAccount account;

  @override
  Widget build(BuildContext context) {
    return HomeSurface(
      child: CupertinoButton(
        padding: AppSpacing.edgeInsetsXs,
        minimumSize: const Size.square(48),
        onPressed: () =>
            openYouTubeMusicCollection(context, collection, account: account),
        child: Row(
          children: [
            ExcludeSemantics(
              child: AlbumArtwork(
                title: collection.title,
                artworkUrl: collection.artworkUrl,
                size: 52,
                borderRadius: AppRadii.small,
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                collection.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: CupertinoColors.label.resolveFrom(context),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class HomeYouTubeCommunityPlaylists extends ConsumerWidget {
  const HomeYouTubeCommunityPlaylists({super.key, required this.region});

  final String region;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final account = ref.watch(activeYouTubeMusicAccountProvider);
    if (account == null) {
      return const SliverToBoxAdapter(child: SizedBox.shrink());
    }

    final provider = youtubeMusicCommunityPlaylistsProvider((account, region));
    final state = ref.watch(provider);
    final page = state.value;
    final collections = youtubeMusicPlaylists(
      page?.sections.expand((section) => section.collections) ?? const [],
    );
    return SliverMainAxisGroup(
      slivers: [
        if (collections.isNotEmpty) ...[
          SliverToBoxAdapter(
            child: HomeSectionHeader(
              title: YouTubeHomePlaylistsPage.communityTitle,
              onSeeAll: () => Navigator.of(context).push(
                CupertinoPageRoute<void>(
                  builder: (_) => YouTubeHomePlaylistsPage.community(
                    account: account,
                    region: region,
                    initial: collections,
                    nextPage: page?.nextPage,
                  ),
                ),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: HomeArtworkShelf(
              key: ValueKey((account, region)),
              itemCount: collections.length.clamp(0, 3),
              itemBuilder: (context, index, width) {
                final playlist = collections[index];
                return HomeArtworkCard(
                  title: playlist.title,
                  subtitle: playlist.subtitle,
                  artworkUrl: playlist.artworkUrl,
                  width: width,
                  onTap: () => openYouTubeMusicCollection(
                    context,
                    playlist,
                    account: account,
                  ),
                );
              },
            ),
          ),
        ],
        if (state.hasError && !state.isLoading)
          SliverToBoxAdapter(
            child: HomeStatus(
              message: 'Could not load community playlists',
              action: 'Retry',
              onPressed: () => ref.invalidate(provider),
            ),
          ),
      ],
    );
  }
}
