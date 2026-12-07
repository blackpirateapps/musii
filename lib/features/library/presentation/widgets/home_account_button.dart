import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/bootstrap/providers.dart';
import '../../../../core/constants/app_constants.dart';
import '../providers/home_feed_provider.dart';
import 'account_info_sheet.dart';
import 'home_surfaces.dart';

class HomeAccountButton extends ConsumerWidget {
  const HomeAccountButton({super.key, required this.source});

  final HomeSource source;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final drive = ref.watch(currentUserProvider).value;
    final youtube = ref.watch(activeYouTubeMusicAccountProvider);
    final showYouTube =
        youtube != null && (source == HomeSource.youtube || drive == null);
    final photo = showYouTube
        ? youtube.photoUrl ??
              ref.watch(youtubeMusicAccountPhotoProvider(youtube)).value
        : drive?.photoUrl;
    final connected = drive != null || youtube != null;
    final label = [
      'Accounts',
      if (drive != null) 'Google Drive connected',
      if (youtube != null) 'YouTube Music connected',
    ].join(', ');
    final dark = CupertinoTheme.brightnessOf(context) == Brightness.dark;
    final foreground = CupertinoColors.label.resolveFrom(context);
    final fallback = Icon(
      CupertinoIcons.person_fill,
      size: 19,
      color: foreground,
    );

    return HomeIconButton(
      label: label,
      onPressed: () => showAccountInfoSheet(context),
      child: SizedBox.square(
        dimension: 44,
        child: Stack(
          children: [
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: dark
                      ? const Color(0x3D7E889B)
                      : const Color(0x72E4DFE8),
                  border: Border.all(
                    color: dark
                        ? const Color(0x55FFFFFF)
                        : const Color(0x29000000),
                  ),
                ),
                child: ClipOval(
                  child: photo == null || photo.isEmpty
                      ? fallback
                      : Image.network(
                          photo,
                          fit: BoxFit.cover,
                          cacheWidth:
                              (44 * MediaQuery.devicePixelRatioOf(context))
                                  .round(),
                          errorBuilder: (_, _, _) => fallback,
                        ),
                ),
              ),
            ),
            if (connected)
              PositionedDirectional(
                end: 0,
                bottom: 0,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: CupertinoColors.systemGreen.resolveFrom(context),
                    border: Border.all(
                      width: 1.5,
                      color: CupertinoTheme.of(context).scaffoldBackgroundColor,
                    ),
                  ),
                  child: const SizedBox.square(dimension: AppSpacing.sm),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
