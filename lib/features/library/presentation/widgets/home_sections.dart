import 'package:flutter/cupertino.dart';

import '../../../../core/constants/app_constants.dart';
import 'home_surfaces.dart';

class HomeSectionHeader extends StatelessWidget {
  const HomeSectionHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.onSeeAll,
    this.minimumActionSize,
  });

  final String title;
  final String? subtitle;
  final VoidCallback? onSeeAll;
  final Size? minimumActionSize;

  @override
  Widget build(BuildContext context) {
    final labels = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(
            title,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.45,
              color: CupertinoColors.label.resolveFrom(context),
            ),
          ),
        ),
        if (subtitle != null)
          Text(
            subtitle!,
            style: TextStyle(fontSize: 14, color: homeSecondaryColor(context)),
          ),
      ],
    );
    final action = onSeeAll == null
        ? null
        : CupertinoButton(
            minimumSize: minimumActionSize ?? const Size.square(48),
            padding: const EdgeInsetsDirectional.only(start: AppSpacing.xs),
            onPressed: onSeeAll,
            child: Semantics(
              label: 'See all ${title.toLowerCase()}',
              excludeSemantics: true,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      'See All',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: homeActionColor(context),
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xxs),
                  Icon(
                    Directionality.of(context) == TextDirection.rtl
                        ? CupertinoIcons.chevron_left
                        : CupertinoIcons.chevron_right,
                    size: 12,
                    color: homeActionColor(context),
                  ),
                ],
              ),
            ),
          );
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.lg,
        AppSpacing.xxs,
      ),
      child: action == null
          ? labels
          : LayoutBuilder(
              builder: (context, constraints) {
                final textSize = MediaQuery.textScalerOf(context).scale(14);
                if (constraints.maxWidth < textSize * 14) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      labels,
                      Align(
                        alignment: AlignmentDirectional.centerEnd,
                        child: action,
                      ),
                    ],
                  );
                }
                return Row(
                  children: [
                    Expanded(child: labels),
                    action,
                  ],
                );
              },
            ),
    );
  }
}

class HomeArtworkShelf extends StatelessWidget {
  const HomeArtworkShelf({
    super.key,
    required this.itemCount,
    required this.itemBuilder,
  });

  final int itemCount;
  final Widget Function(BuildContext context, int index, double width)
  itemBuilder;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final cardWidth =
            ((constraints.maxWidth - 2 * AppSpacing.lg - 2 * AppSpacing.sm) / 3)
                .clamp(86.0, 152.0);
        final scaler = MediaQuery.textScalerOf(context);
        final labelsHeight = (scaler.scale(15) + scaler.scale(13)) * 1.28;
        return SizedBox(
          height: cardWidth + labelsHeight + AppSpacing.xxs,
          child: ListView.separated(
            primary: false,
            padding: AppSpacing.horizontalLg,
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            itemCount: itemCount,
            separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.sm),
            itemBuilder: (context, index) {
              final card = itemBuilder(context, index, cardWidth);
              return Align(
                key: card.key,
                alignment: AlignmentDirectional.topStart,
                child: card,
              );
            },
          ),
        );
      },
    );
  }
}

class HomeStatus extends StatelessWidget {
  const HomeStatus({
    super.key,
    required this.message,
    this.action,
    this.onPressed,
    this.loading = false,
    this.minimumActionSize,
  });

  final String message;
  final String? action;
  final VoidCallback? onPressed;
  final bool loading;
  final Size? minimumActionSize;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.xs,
        AppSpacing.lg,
        0,
      ),
      child: HomeSurface(
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.sm,
            vertical: AppSpacing.xs,
          ),
          child: Wrap(
            spacing: AppSpacing.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (loading) const CupertinoActivityIndicator(),
              Text(
                message,
                style: TextStyle(
                  fontSize: 14,
                  color: homeSecondaryColor(context),
                ),
              ),
              if (action != null)
                CupertinoButton(
                  minimumSize: minimumActionSize ?? const Size.square(48),
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.xxs,
                  ),
                  onPressed: onPressed,
                  child: Text(
                    action!,
                    style: TextStyle(
                      fontSize: 14,
                      color: homeActionColor(context),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
