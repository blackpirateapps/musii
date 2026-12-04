import 'package:flutter/cupertino.dart';

import '../../../../core/constants/app_constants.dart';
import 'album_artwork.dart';
import 'home_surfaces.dart';

const artistCollectionAspectRatio = 1.45;

class ArtistCollectionGrid extends StatelessWidget {
  const ArtistCollectionGrid({
    super.key,
    required this.itemCount,
    required this.itemBuilder,
  });

  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;

  @override
  Widget build(BuildContext context) => SliverPadding(
    padding: AppSpacing.horizontalLg,
    sliver: SliverLayoutBuilder(
      builder: (context, constraints) {
        const gap = AppSpacing.sm;
        final width = constraints.crossAxisExtent;
        final columns = width >= 560 ? 3 : 2;
        final cardWidth = (width - gap * (columns - 1)) / columns;
        final text = MediaQuery.textScalerOf(context);
        final captionHeight = (text.scale(15) + text.scale(13)) * 1.3 + 18;
        return SliverGrid.builder(
          itemCount: itemCount,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            crossAxisSpacing: gap,
            mainAxisSpacing: gap,
            mainAxisExtent:
                cardWidth / artistCollectionAspectRatio + captionHeight,
          ),
          itemBuilder: (context, index) => Align(
            alignment: AlignmentDirectional.topStart,
            child: itemBuilder(context, index),
          ),
        );
      },
    ),
  );
}

class ArtistCollectionCard extends StatelessWidget {
  const ArtistCollectionCard({
    super.key,
    required this.title,
    required this.onTap,
    this.subtitle,
    this.artworkPath,
    this.artworkUrl,
  });

  final String title;
  final String? subtitle;
  final String? artworkPath;
  final String? artworkUrl;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => CupertinoButton(
    padding: EdgeInsets.zero,
    onPressed: onTap,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        ExcludeSemantics(
          child: AspectRatio(
            aspectRatio: artistCollectionAspectRatio,
            child: AlbumArtwork(
              artworkPath: artworkPath,
              artworkUrl: artworkUrl,
              title: title,
              artist: subtitle,
              size: double.infinity,
              borderRadius: AppRadii.small,
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.xxs),
        Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: CupertinoColors.label.resolveFrom(context),
          ),
        ),
        if (subtitle case final detail? when detail.isNotEmpty)
          Text(
            detail,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 13, color: homeSecondaryColor(context)),
          ),
      ],
    ),
  );
}
