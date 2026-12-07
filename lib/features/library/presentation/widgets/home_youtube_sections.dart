import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/bootstrap/providers.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../youtube_music/data/youtube_music_repository.dart';
import '../../../youtube_music/domain/youtube_music_account.dart';
import '../../../youtube_music/domain/youtube_music_collection.dart';
import '../../../youtube_music/presentation/youtube_music_account_feed_page.dart';
import '../../../youtube_music/presentation/youtube_music_account_tile.dart';
import '../../../youtube_music/presentation/youtube_music_catalog_widgets.dart';
import 'album_artwork.dart';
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
    final byId = <String, YouTubeMusicCollection>{};
    for (final section in page?.sections ?? const <YouTubeMusicSection>[]) {
      for (final collection in section.collections) {
        if (collection.category == YouTubeMusicCategory.playlists) {
          byId.putIfAbsent(collection.browseId, () => collection);
        }
      }
    }
    final visible = byId.values.firstOrNull;
    final hasMore = byId.length > 1 || page?.nextPage != null;
    if (visible == null && !hasMore) {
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
            onSeeAll: hasMore
                ? () => Navigator.of(context).push(
                    CupertinoPageRoute<void>(
                      builder: (_) => const YouTubeMusicAccountFeedPage.mixes(),
                    ),
                  )
                : null,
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
        if (visible != null)
          SliverToBoxAdapter(
            child: Padding(
              padding: AppSpacing.horizontalLg,
              child: _CompactMix(collection: visible, account: account),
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
