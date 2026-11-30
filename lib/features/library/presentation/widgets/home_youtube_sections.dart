import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/bootstrap/providers.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../youtube_music/domain/youtube_music_account.dart';
import '../../../youtube_music/domain/youtube_music_collection.dart';
import '../../../youtube_music/presentation/youtube_music_account_feed_page.dart';
import '../../../youtube_music/presentation/youtube_music_account_tile.dart';
import '../../../youtube_music/presentation/youtube_music_catalog_widgets.dart';
import 'album_artwork.dart';
import 'home_artwork_card.dart';
import 'home_sections.dart';
import 'home_surfaces.dart';

class HomeYouTubeAccount extends ConsumerWidget {
  const HomeYouTubeAccount({super.key, this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final signedIn = ref.watch(activeYouTubeMusicAccountProvider) != null;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.lg,
        compact ? AppSpacing.xs : AppSpacing.sm,
        AppSpacing.lg,
        0,
      ),
      child: HomeSurface(
        child: signedIn
            ? LayoutBuilder(
                builder: (context, constraints) {
                  final scale = MediaQuery.textScalerOf(context).scale(14);
                  const account = YouTubeMusicAccountTile(showStatus: true);
                  final library = CupertinoButton(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.sm,
                    ),
                    onPressed: () => Navigator.of(context).push(
                      CupertinoPageRoute<void>(
                        builder: (_) =>
                            const YouTubeMusicAccountFeedPage.library(),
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
              )
            : const YouTubeMusicAccountTile(),
      ),
    );
  }
}

class HomeYouTubeMixes extends ConsumerWidget {
  const HomeYouTubeMixes({super.key, required this.compact});

  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final account = ref.watch(activeYouTubeMusicAccountProvider);
    if (account == null) {
      return compact
          ? const SliverMainAxisGroup(
              slivers: [
                SliverToBoxAdapter(
                  child: HomeSectionHeader(
                    title: 'Mixes for You',
                    subtitle: 'YouTube Music',
                  ),
                ),
                SliverToBoxAdapter(child: HomeYouTubeAccount(compact: true)),
              ],
            )
          : const SliverToBoxAdapter(child: SizedBox.shrink());
    }

    final provider = youtubeMusicMixesProvider(account);
    final mixes = ref.watch(provider);
    final page = mixes.value;
    final byId = <String, YouTubeMusicCollection>{
      for (final section in page?.sections ?? const [])
        for (final collection in section.collections)
          if (collection.category == YouTubeMusicCategory.playlists)
            collection.browseId: collection,
    };
    final previewCount = compact ? 1 : 2;
    final visible = byId.values.take(previewCount).toList();
    final hasMore = byId.length > previewCount || page?.nextPage != null;
    if (visible.isEmpty && !hasMore && !mixes.isLoading && !mixes.hasError) {
      return const SliverToBoxAdapter(child: SizedBox.shrink());
    }

    return SliverMainAxisGroup(
      slivers: [
        SliverToBoxAdapter(
          child: HomeSectionHeader(
            title: 'Mixes for You',
            subtitle: compact ? 'YouTube Music' : null,
            onSeeAll: hasMore
                ? () => Navigator.of(context).push(
                    CupertinoPageRoute<void>(
                      builder: (_) => const YouTubeMusicAccountFeedPage.mixes(),
                    ),
                  )
                : null,
          ),
        ),
        if (mixes.isLoading && page == null)
          const SliverToBoxAdapter(
            child: HomeStatus(message: 'Loading mixes…', loading: true),
          ),
        if (mixes.hasError)
          SliverToBoxAdapter(
            child: HomeStatus(
              message: 'Could not load mixes',
              action: 'Retry',
              onPressed: () => ref.invalidate(provider),
            ),
          ),
        if (visible.isNotEmpty)
          SliverToBoxAdapter(
            child: Padding(
              padding: AppSpacing.horizontalLg,
              child: compact
                  ? _CompactMix(collection: visible.first, account: account)
                  : LayoutBuilder(
                      builder: (context, constraints) {
                        final width =
                            ((constraints.maxWidth - AppSpacing.sm) / 2).clamp(
                              0.0,
                              240.0,
                            );
                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            for (
                              var index = 0;
                              index < visible.length;
                              index++
                            ) ...[
                              if (index > 0)
                                const SizedBox(width: AppSpacing.sm),
                              HomeArtworkCard(
                                key: ValueKey(visible[index].browseId),
                                title: visible[index].title,
                                artworkUrl: visible[index].artworkUrl,
                                width: width,
                                onTap: () => openYouTubeMusicCollection(
                                  context,
                                  visible[index],
                                  account: account,
                                ),
                              ),
                            ],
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
            const SizedBox(width: AppSpacing.xs),
            Icon(
              CupertinoIcons.chevron_right,
              color: homeSecondaryColor(context),
              size: 16,
            ),
            const SizedBox(width: AppSpacing.xs),
          ],
        ),
      ),
    );
  }
}
