import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/rendering.dart' show RenderAbstractViewport;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/bootstrap/providers.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../youtube_music/domain/youtube_music_account.dart';
import '../../../youtube_music/domain/youtube_music_collection.dart';
import '../../../youtube_music/presentation/youtube_music_account_tile.dart';
import '../../../youtube_music/presentation/youtube_music_catalog_widgets.dart';
import '../pages/album_detail_page.dart';
import '../providers/home_feed_provider.dart';
import '../providers/library_feed_provider.dart';
import 'album_artwork.dart';
import 'home_sections.dart';
import 'home_surfaces.dart';
import 'library_list_controls.dart';
import 'track_selection.dart';

const libraryGutter = 18.0;
const libraryGridGap = AppSpacing.sm;

Color librarySurfaceColor(BuildContext context) =>
    CupertinoTheme.brightnessOf(context) == Brightness.dark
    ? const Color(0x1B9BA0B2)
    : const Color(0xA6FFFFFF);

Color libraryBorderColor(BuildContext context) =>
    CupertinoTheme.brightnessOf(context) == Brightness.dark
    ? const Color(0x2BFFFFFF)
    : const Color(0x260C0D12);

BoxDecoration librarySurface(
  BuildContext context, {
  double radius = AppRadii.card,
  Color? color,
  Color? border,
}) => BoxDecoration(
  color: color ?? librarySurfaceColor(context),
  borderRadius: BorderRadius.circular(radius),
  border: Border.all(color: border ?? libraryBorderColor(context), width: 0.75),
);

class LibraryScaffold extends StatelessWidget {
  const LibraryScaffold({
    super.key,
    required this.controller,
    required this.slivers,
    this.songSelectionId,
  });

  final ScrollController controller;
  final List<Widget> slivers;
  final Object? songSelectionId;

  @override
  Widget build(BuildContext context) {
    final dark = CupertinoTheme.brightnessOf(context) == Brightness.dark;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarIconBrightness: dark ? Brightness.light : Brightness.dark,
        statusBarBrightness: dark ? Brightness.dark : Brightness.light,
      ),
      child: CupertinoPageScaffold(
        child: Stack(
          children: [
            Positioned.fill(child: TwilightBackdrop(light: !dark)),
            SafeArea(
              bottom: false,
              child: CustomScrollView(
                controller: controller,
                primary: false,
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                physics: const BouncingScrollPhysics(
                  parent: AlwaysScrollableScrollPhysics(),
                ),
                slivers: [
                  ...slivers,
                  const SliverToBoxAdapter(
                    child: SizedBox(height: AppSpacing.md),
                  ),
                ],
              ).withTrackSelection(scopeId: songSelectionId),
            ),
          ],
        ),
      ),
    );
  }
}

class LibraryTitle extends StatelessWidget {
  const LibraryTitle(this.title, {super.key});

  final String title;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Text(
      title,
      style: TextStyle(
        fontSize: 32,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.75,
        color: CupertinoColors.label.resolveFrom(context),
      ),
    ),
  );
}

class LibrarySourceChips extends StatefulWidget {
  const LibrarySourceChips({
    super.key,
    required this.source,
    required this.onSelect,
  });

  final HomeSource source;
  final ValueChanged<HomeSource> onSelect;

  @override
  State<LibrarySourceChips> createState() => _LibrarySourceChipsState();
}

class _LibrarySourceChipsState extends State<LibrarySourceChips> {
  final _keys = {for (final source in HomeSource.values) source: GlobalKey()};

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _revealSelection();
  }

  @override
  void didUpdateWidget(LibrarySourceChips oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.source != oldWidget.source) _revealSelection();
  }

  void _revealSelection() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final chip = _keys[widget.source]?.currentContext;
      final render = chip?.findRenderObject();
      if (chip == null || render == null) return;
      final position = Scrollable.of(chip, axis: Axis.horizontal).position;
      if (position.maxScrollExtent == 0) return;

      final viewport = RenderAbstractViewport.of(render);
      final start = viewport.getOffsetToReveal(render, 0).offset;
      final end = viewport.getOffsetToReveal(render, 1).offset;
      final target = position.pixels
          .clamp(math.min(start, end), math.max(start, end))
          .clamp(position.minScrollExtent, position.maxScrollExtent);
      if (target != position.pixels) position.jumpTo(target.toDouble());
    });
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final scaler = MediaQuery.textScalerOf(context);
        const gap = 9.0;
        final minimum = scaler.scale(13) * 19 + 58;
        final fit = constraints.maxWidth >= minimum;
        final width = constraints.maxWidth - gap * 2;
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            spacing: gap,
            children: [
              for (final (index, item) in HomeSource.values.indexed)
                _LibrarySourceChip(
                  key: _keys[item],
                  width: fit ? width * const [0.29, 0.32, 0.39][index] : null,
                  source: item,
                  selected: widget.source == item,
                  onTap: () => widget.onSelect(item),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _LibrarySourceChip extends StatelessWidget {
  const _LibrarySourceChip({
    super.key,
    required this.source,
    required this.width,
    required this.selected,
    required this.onTap,
  });

  final HomeSource source;
  final double? width;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final dark = CupertinoTheme.brightnessOf(context) == Brightness.dark;
    final accent = homeActionColor(context);
    return Semantics(
      selected: selected,
      child: CupertinoButton(
        minimumSize: const Size.square(48),
        padding: const EdgeInsets.symmetric(vertical: 5),
        onPressed: onTap,
        child: Container(
          width: width,
          decoration: librarySurface(
            context,
            radius: AppRadii.circular,
            color: selected
                ? accent.withValues(alpha: dark ? 0.34 : 0.12)
                : (dark ? const Color(0x385F6072) : const Color(0xA6FFFFFF)),
            border: selected ? accent : null,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          child: Text(
            source.label,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: CupertinoColors.label.resolveFrom(context),
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}

void openLibraryAlbum(
  BuildContext context,
  WidgetRef ref,
  LibraryAlbum album, {
  YouTubeMusicAccount? account,
}) {
  FocusScope.of(context).unfocus();
  if (album.drive case final drive?) {
    Navigator.of(context).push(
      CupertinoPageRoute<void>(
        builder: (_) => AlbumDetailPage(albumId: drive.id),
      ),
    );
  } else {
    if (account == null ||
        !identical(account, ref.read(activeYouTubeMusicAccountProvider))) {
      return;
    }
    openYouTubeMusicCollection(context, album.youtube!, account: account);
  }
}

class LibraryAlbumCard extends StatelessWidget {
  const LibraryAlbumCard({
    super.key,
    required this.album,
    required this.width,
    required this.onTap,
  });

  final LibraryAlbum album;
  final double width;
  final VoidCallback onTap;

  static double labelsHeight(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    return 9 + 1.21 * (scaler.scale(16) + scaler.scale(13) + scaler.scale(12));
  }

  @override
  Widget build(BuildContext context) {
    final secondary = TextStyle(
      fontSize: 13,
      height: 1.2,
      color: homeSecondaryColor(context),
    );
    return CupertinoButton(
      padding: EdgeInsets.zero,
      alignment: AlignmentDirectional.topStart,
      minimumSize: const Size.square(48),
      onPressed: onTap,
      child: SizedBox(
        width: width,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ExcludeSemantics(
              child: AlbumArtwork(
                size: width,
                borderRadius: AppRadii.card,
                artworkPath: album.artworkPath,
                artworkUrl: album.artworkUrl,
                title: album.title,
                artist: album.artist,
              ),
            ),
            const SizedBox(height: 4),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    album.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 16,
                      height: 1.2,
                      fontWeight: FontWeight.w600,
                      color: CupertinoColors.label.resolveFrom(context),
                    ),
                  ),
                  Text(
                    album.artist ?? 'Unknown Artist',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: secondary,
                  ),
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      ExcludeSemantics(
                        child: album.source == HomeSource.drive
                            ? CustomPaint(
                                size: const Size.square(15),
                                painter: _DriveSourceGlyph(secondary.color!),
                              )
                            : Icon(
                                CupertinoIcons.play_circle,
                                size: 15,
                                color: secondary.color,
                              ),
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          album.source.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: secondary.copyWith(fontSize: 12),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DriveSourceGlyph extends CustomPainter {
  const _DriveSourceGlyph(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 16, size.height / 16);
    final paint = Paint()..color = color;
    canvas.drawPath(
      Path()
        ..moveTo(6, 1)
        ..lineTo(10, 1)
        ..lineTo(15.7, 10.6)
        ..lineTo(11.5, 10.6)
        ..close(),
      paint,
    );
    canvas.drawPath(
      Path()
        ..moveTo(5.2, 1.7)
        ..lineTo(7.3, 5.4)
        ..lineTo(2.2, 14.2)
        ..lineTo(0.1, 10.6)
        ..close(),
      paint,
    );
    canvas.drawPath(
      Path()
        ..moveTo(4.5, 11.6)
        ..lineTo(15.4, 11.6)
        ..lineTo(13.5, 15)
        ..lineTo(2.6, 15)
        ..close(),
      paint,
    );
  }

  @override
  bool shouldRepaint(_DriveSourceGlyph oldDelegate) =>
      color != oldDelegate.color;
}

class LibrarySortButton extends StatelessWidget {
  const LibrarySortButton({
    super.key,
    required this.sort,
    required this.options,
    required this.onChanged,
  });

  final LibrarySort sort;
  final List<LibrarySort> options;
  final ValueChanged<LibrarySort> onChanged;

  String get _label => switch (sort) {
    LibrarySort.nameAscending || LibrarySort.nameDescending => 'Title',
    _ => sort.label,
  };

  Future<void> _select(BuildContext context) async {
    FocusScope.of(context).unfocus();
    final selected = await showCupertinoModalPopup<LibrarySort>(
      context: context,
      builder: (context) => CupertinoActionSheet(
        title: const Text('Sort Library'),
        actions: [
          for (final option in options)
            CupertinoActionSheetAction(
              isDefaultAction: option == sort,
              onPressed: () => Navigator.pop(context, option),
              child: Text(switch (option) {
                LibrarySort.nameAscending => 'Title (A–Z)',
                LibrarySort.nameDescending => 'Title (Z–A)',
                _ => option.label,
              }),
            ),
        ],
        cancelButton: CupertinoActionSheetAction(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
      ),
    );
    if (selected != null && context.mounted) onChanged(selected);
  }

  @override
  Widget build(BuildContext context) => CupertinoButton(
    padding: const EdgeInsets.symmetric(horizontal: 2),
    minimumSize: const Size.square(48),
    onPressed: () => _select(context),
    child: Semantics(
      label:
          'Sort by ${switch (sort) {
            LibrarySort.nameAscending => 'Title, ascending',
            LibrarySort.nameDescending => 'Title, descending',
            _ => _label,
          }}',
      excludeSemantics: true,
      child: IconTheme(
        data: IconThemeData(color: CupertinoColors.label.resolveFrom(context)),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(CupertinoIcons.sort_down, size: 16),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                _label,
                style: TextStyle(
                  fontSize: 13,
                  color: CupertinoColors.label.resolveFrom(context),
                ),
              ),
            ),
            const SizedBox(width: 6),
            const Icon(CupertinoIcons.chevron_down, size: 11),
          ],
        ),
      ),
    ),
  );
}

class LibraryLoading extends StatelessWidget {
  const LibraryLoading({super.key, required this.source});

  final HomeSource source;

  @override
  Widget build(BuildContext context) => Padding(
    padding: AppSpacing.edgeInsetsMd,
    child: Semantics(
      label: 'Loading ${source.label}',
      child: const Center(child: CupertinoActivityIndicator()),
    ),
  );
}

class LibraryAccountStatus extends ConsumerWidget {
  const LibraryAccountStatus({
    super.key,
    required this.account,
    required this.category,
    required this.feed,
    this.landing = false,
    this.hasSavedCollections = false,
  });

  final YouTubeMusicAccount? account;
  final YouTubeMusicCategory category;
  final AsyncValue<LibraryAccountPage>? feed;
  final bool landing;
  final bool hasSavedCollections;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final active = account;
    if (active == null) {
      return const Padding(
        padding: EdgeInsets.symmetric(horizontal: libraryGutter),
        child: YouTubeMusicAccountTile(compact: true),
      );
    }
    final provider = libraryAccountFeedProvider((active, category));
    final data = feed?.asData?.value;
    if (feed?.isLoading == true) {
      return const LibraryLoading(source: HomeSource.youtube);
    }
    if (feed?.hasError == true) {
      return HomeStatus(
        message: 'YouTube Music · ${youtubeMusicErrorMessage(feed!.error!)}',
        minimumActionSize: const Size.square(48),
        action: 'Retry',
        onPressed: () => ref.invalidate(provider),
      );
    }
    if (landing) return const SizedBox.shrink();
    if (data?.loadingMore == true) {
      return const LibraryLoading(source: HomeSource.youtube);
    }
    final pageError = data?.pageError;
    if (pageError != null) {
      return HomeStatus(
        message: 'YouTube Music · ${youtubeMusicErrorMessage(pageError)}',
        minimumActionSize: const Size.square(48),
        action: 'Retry',
        onPressed: () => ref.read(provider.notifier).loadMore(),
      );
    }
    if (data?.nextPage != null) {
      return Center(
        child: CupertinoButton(
          minimumSize: const Size.square(48),
          onPressed: () => ref.read(provider.notifier).loadMore(),
          child: const Text('Load more'),
        ),
      );
    }
    if (!hasSavedCollections &&
        data != null &&
        data.tracks.isEmpty &&
        data.collections.isEmpty) {
      return HomeStatus(
        message: 'No ${category.label.toLowerCase()} saved on YouTube Music.',
      );
    }
    return const SizedBox.shrink();
  }
}
