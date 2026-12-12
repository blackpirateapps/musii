import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/bootstrap/providers.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../playback/presentation/widgets/mini_player.dart';
import '../../../youtube_music/domain/youtube_music_collection.dart';
import 'album_artwork.dart';
import 'home_surfaces.dart';

class HomeCollectionPage extends ConsumerWidget {
  const HomeCollectionPage({
    super.key,
    required this.title,
    required this.slivers,
  });

  final String title;
  final List<Widget> slivers;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hasTrack = ref.watch(
      playerStateProvider.select((state) => state.value?.currentTrack != null),
    );
    final background = CupertinoColors.systemBackground.resolveFrom(context);
    return CupertinoPageScaffold(
      backgroundColor: background,
      child: SafeArea(
        top: false,
        bottom: false,
        child: CustomScrollView(
          physics: const BouncingScrollPhysics(
            parent: AlwaysScrollableScrollPhysics(),
          ),
          slivers: [
            CupertinoSliverNavigationBar(
              largeTitle: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: Text(title, maxLines: 1),
              ),
              middle: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
              alwaysShowMiddle: false,
              backgroundColor: background.withValues(alpha: 0.87),
              border: null,
            ),
            SliverLayoutBuilder(
              builder: (context, constraints) {
                final gutter = math.max(
                  AppSpacing.lg,
                  (constraints.crossAxisExtent - 840) / 2,
                );
                return SliverPadding(
                  padding: EdgeInsets.fromLTRB(
                    gutter,
                    AppSpacing.xs,
                    gutter,
                    0,
                  ),
                  sliver: SliverMainAxisGroup(slivers: slivers),
                );
              },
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

class HomeCollectionGrid extends StatelessWidget {
  const HomeCollectionGrid({
    super.key,
    required this.collections,
    required this.onOpen,
  });

  final List<YouTubeMusicCollection> collections;
  final void Function(BuildContext, YouTubeMusicCollection) onOpen;

  @override
  Widget build(BuildContext context) {
    return SliverLayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.crossAxisExtent;
        final minWidth = math.max(
          124.0,
          MediaQuery.textScalerOf(context).scale(15) * 6,
        );
        const spacing = AppSpacing.md;
        final columns = ((width + spacing) / (minWidth + spacing))
            .floor()
            .clamp(1, 4);
        final cellWidth = (width - spacing * (columns - 1)) / columns;
        return SliverList.builder(
          itemCount: (collections.length / columns).ceil(),
          itemBuilder: (context, row) => Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.lg),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: spacing,
              children: [
                for (final item
                    in collections.skip(row * columns).take(columns))
                  SizedBox(
                    key: ValueKey(item.browseId),
                    width: cellWidth,
                    child: _CollectionCard(
                      item: item,
                      width: cellWidth,
                      onOpen: () => onOpen(context, item),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _CollectionCard extends StatelessWidget {
  const _CollectionCard({
    required this.item,
    required this.width,
    required this.onOpen,
  });

  final YouTubeMusicCollection item;
  final double width;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final artist = item.category == YouTubeMusicCategory.artists;
    final artworkSize = artist ? width * 0.82 : width;
    final artworkRadius = switch (item.category) {
      YouTubeMusicCategory.artists => artworkSize / 2,
      YouTubeMusicCategory.albums => AppRadii.small,
      _ => AppRadii.card,
    };
    return CupertinoButton(
      padding: EdgeInsets.zero,
      onPressed: onOpen,
      child: Column(
        crossAxisAlignment: artist
            ? CrossAxisAlignment.center
            : CrossAxisAlignment.start,
        children: [
          ExcludeSemantics(
            child: AlbumArtwork(
              title: item.title,
              artist: item.subtitle,
              artworkUrl: item.artworkUrl,
              size: artworkSize,
              borderRadius: artworkRadius,
              showPlaceholderWhileLoading: true,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            item.title,
            textAlign: artist ? TextAlign.center : TextAlign.start,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: CupertinoColors.label.resolveFrom(context),
              fontSize: 16,
              fontWeight: FontWeight.w600,
              height: 1.2,
            ),
          ),
          if (item.subtitle case final subtitle?)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.xxs),
              child: Text(
                subtitle,
                textAlign: artist ? TextAlign.center : TextAlign.start,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: homeSecondaryColor(context),
                  fontSize: 13,
                  height: 1.2,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class HomePlaylistList extends StatelessWidget {
  const HomePlaylistList({
    super.key,
    required this.playlists,
    required this.onOpen,
  });

  final List<YouTubeMusicCollection> playlists;
  final void Function(BuildContext, YouTubeMusicCollection) onOpen;

  @override
  Widget build(BuildContext context) {
    return SliverList.builder(
      itemCount: playlists.length,
      itemBuilder: (context, index) {
        final playlist = playlists[index];
        final first = index == 0;
        final last = index == playlists.length - 1;
        const artworkSize = 64.0;
        const radius = Radius.circular(AppRadii.card);
        return DecoratedBox(
          key: ValueKey(playlist.browseId),
          decoration: BoxDecoration(
            color: CupertinoColors.secondarySystemGroupedBackground.resolveFrom(
              context,
            ),
            borderRadius: BorderRadius.vertical(
              top: first ? radius : Radius.zero,
              bottom: last ? radius : Radius.zero,
            ),
          ),
          child: Column(
            children: [
              CupertinoButton(
                minimumSize: const Size.square(48),
                padding: AppSpacing.edgeInsetsSm,
                onPressed: () => onOpen(context, playlist),
                child: Row(
                  spacing: AppSpacing.sm,
                  children: [
                    ExcludeSemantics(
                      child: AlbumArtwork(
                        title: playlist.title,
                        artist: playlist.subtitle,
                        artworkUrl: playlist.artworkUrl,
                        size: artworkSize,
                        borderRadius: AppRadii.small,
                        showPlaceholderWhileLoading: true,
                      ),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: AppSpacing.xxs,
                        children: [
                          Text(
                            playlist.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: CupertinoColors.label.resolveFrom(context),
                              fontSize: 17,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          if (playlist.subtitle case final subtitle?)
                            Text(
                              subtitle,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: homeSecondaryColor(context),
                                fontSize: 14,
                              ),
                            ),
                        ],
                      ),
                    ),
                    const CupertinoListTileChevron(),
                  ],
                ),
              ),
              if (!last)
                Padding(
                  padding: const EdgeInsetsDirectional.only(
                    start: artworkSize + 2 * AppSpacing.sm,
                    end: AppSpacing.sm,
                  ),
                  child: ColoredBox(
                    color: CupertinoColors.separator.resolveFrom(context),
                    child: const SizedBox(height: 0.5, width: double.infinity),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
