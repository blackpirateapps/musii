import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/bootstrap/providers.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../playback/presentation/widgets/mini_player.dart';
import '../../../youtube_music/presentation/youtube_music_account_tile.dart';
import '../../../youtube_music/presentation/youtube_music_discovery_sliver.dart';
import '../providers/home_feed_provider.dart';
import '../widgets/account_info_sheet.dart';
import '../widgets/continue_listening_card.dart';
import '../widgets/home_artwork_card.dart';
import '../widgets/home_drive_shelves.dart';
import '../widgets/home_sections.dart';
import '../widgets/home_surfaces.dart';
import '../widgets/home_youtube_sections.dart';
import 'home_track_list_page.dart';

class HomePage extends ConsumerStatefulWidget {
  const HomePage({super.key});

  @override
  ConsumerState<HomePage> createState() => _HomePageState();
}

class _HomePageState extends ConsumerState<HomePage> {
  final _scroll = ScrollController();
  HomeSource _source = HomeSource.all;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _select(HomeSource source) {
    if (source == _source) return;
    FocusScope.of(context).unfocus();
    if (_scroll.hasClients) _scroll.jumpTo(0);
    setState(() => _source = source);
  }

  Future<void> _refresh() async {
    final account = ref.read(activeYouTubeMusicAccountProvider);
    await Future.wait<void>([
      if (account != null)
        ref
            .refresh(youtubeMusicMixesProvider(account).future)
            .then<void>((_) {}, onError: (Object _) {}),
      if (_source == HomeSource.youtube)
        ref
            .refresh(youtubeMusicHomeProvider.future)
            .then<void>((_) {}, onError: (Object _) {}),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final dark = CupertinoTheme.brightnessOf(context) == Brightness.dark;
    final hasMiniPlayer = ref.watch(
      playerStateProvider.select((state) => state.value?.currentTrack != null),
    );
    final youtube = _source == HomeSource.youtube;
    final bottom = MiniPlayer.bottomClearance(context, hasTrack: hasMiniPlayer);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarIconBrightness: dark ? Brightness.light : Brightness.dark,
        statusBarBrightness: dark ? Brightness.dark : Brightness.light,
      ),
      child: CupertinoPageScaffold(
        backgroundColor: CupertinoTheme.of(context).scaffoldBackgroundColor,
        child: Stack(
          children: [
            if (dark) const Positioned.fill(child: _TwilightBackdrop()),
            CustomScrollView(
              controller: _scroll,
              primary: false,
              physics: const BouncingScrollPhysics(
                parent: AlwaysScrollableScrollPhysics(),
              ),
              slivers: [
                if (_source != HomeSource.drive)
                  CupertinoSliverRefreshControl(onRefresh: _refresh),
                SliverToBoxAdapter(
                  child: _HomeHeader(source: _source, onSelect: _select),
                ),
                if (youtube)
                  const SliverToBoxAdapter(child: HomeYouTubeAccount())
                else
                  _ContinueListening(source: _source),
                if (youtube) const HomeYouTubeMixes(compact: false),
                _RecentlyPlayed(key: ValueKey(_source), source: _source),
                if (_source == HomeSource.all)
                  const HomeYouTubeMixes(compact: true),
                if (youtube) ...[
                  const SliverToBoxAdapter(
                    child: HomeSectionHeader(title: 'Discover YouTube Music'),
                  ),
                  const YouTubeMusicDiscoverySliver(browse: true),
                ] else
                  HomeDriveShelves(
                    key: ValueKey((HomeDriveShelves, _source)),
                    showSetup: _source == HomeSource.drive,
                  ),
                SliverToBoxAdapter(child: SizedBox(height: bottom)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _TwilightBackdrop extends StatelessWidget {
  const _TwilightBackdrop();

  @override
  Widget build(BuildContext context) {
    return const RepaintBoundary(
      child: Stack(
        children: [
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: 430,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: Alignment(0.94, -0.92),
                  radius: 1.12,
                  colors: [
                    Color(0xE51C2941),
                    Color(0x75192336),
                    Color(0x00192336),
                  ],
                  stops: [0, 0.50, 1],
                ),
              ),
            ),
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: 400,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: Alignment(-0.65, -0.76),
                  radius: 0.98,
                  colors: [
                    Color(0xDF49302B),
                    Color(0xAD38262D),
                    Color(0x40322333),
                    Color(0x00322333),
                  ],
                  stops: [0, 0.38, 0.68, 1],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HomeHeader extends ConsumerWidget {
  const _HomeHeader({required this.source, required this.onSelect});

  final HomeSource source;
  final ValueChanged<HomeSource> onSelect;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final youtube = source == HomeSource.youtube;
    final user = youtube ? null : ref.watch(currentUserProvider).value;
    final connected = youtube
        ? ref.watch(activeYouTubeMusicAccountProvider) != null
        : user != null;
    final name = user?.displayName;
    final photoUrl = user?.photoUrl;
    final dark = CupertinoTheme.brightnessOf(context) == Brightness.dark;
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.md,
          AppSpacing.lg,
          0,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(
                      AppGreeting.getGreeting(),
                      style: TextStyle(
                        fontSize: 32,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.7,
                        color: CupertinoColors.label.resolveFrom(context),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                HomeIconButton(
                  label:
                      '${youtube ? HomeSource.youtube.label : HomeSource.drive.label} account, '
                      '${connected ? 'connected' : 'disconnected'}',
                  onPressed: () {
                    if (youtube) {
                      showCupertinoModalPopup<void>(
                        context: context,
                        builder: (context) => CupertinoPopupSurface(
                          child: SafeArea(
                            top: false,
                            child: Padding(
                              padding: AppSpacing.edgeInsetsSm,
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const YouTubeMusicAccountTile(
                                    showStatus: true,
                                    manageAccount: true,
                                  ),
                                  CupertinoButton(
                                    onPressed: () => Navigator.pop(context),
                                    child: const Text('Done'),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    } else {
                      showAccountInfoSheet(context, user, ref);
                    }
                  },
                  child: SizedBox.square(
                    dimension: 44,
                    child: Stack(
                      children: [
                        Positioned.fill(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: dark
                                  ? const Color(0x297E889B)
                                  : CupertinoColors.systemGrey5.resolveFrom(
                                      context,
                                    ),
                              border: Border.all(
                                color: dark
                                    ? const Color(0x48FFFFFF)
                                    : const Color(0x1A000000),
                              ),
                            ),
                            child: ClipOval(
                              child: photoUrl != null && photoUrl.isNotEmpty
                                  ? Image.network(
                                      photoUrl,
                                      fit: BoxFit.cover,
                                      cacheWidth:
                                          (44 *
                                                  MediaQuery.devicePixelRatioOf(
                                                    context,
                                                  ))
                                              .round(),
                                      errorBuilder: (_, _, _) => Center(
                                        child: Text(
                                          name == null || name.isEmpty
                                              ? 'U'
                                              : name.characters.first
                                                    .toUpperCase(),
                                          style: TextStyle(
                                            color: homeActionColor(context),
                                          ),
                                        ),
                                      ),
                                    )
                                  : Center(
                                      child: Icon(
                                        CupertinoIcons.person_fill,
                                        size: 19,
                                        color: CupertinoColors.label
                                            .resolveFrom(context),
                                      ),
                                    ),
                            ),
                          ),
                        ),
                        if (connected)
                          Positioned(
                            right: 0,
                            bottom: 0,
                            child: Container(
                              width: 11,
                              height: 11,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: CupertinoColors.systemGreen.resolveFrom(
                                  context,
                                ),
                                border: Border.all(
                                  width: 1.5,
                                  color: CupertinoTheme.of(context)
                                      .scaffoldBackgroundColor,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            LayoutBuilder(
              builder: (context, constraints) {
                final scaled = MediaQuery.textScalerOf(context).scale(14);
                Widget pill(HomeSource option, {bool fill = false}) {
                  final selected = option == source;
                  final accent = homeActionColor(context);
                  return Semantics(
                    selected: selected,
                    child: CupertinoButton(
                      padding: EdgeInsets.zero,
                      onPressed: () => onSelect(option),
                      child: Container(
                        width: fill ? double.infinity : null,
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.xs,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(
                            AppRadii.circular,
                          ),
                          color: selected
                              ? accent.withValues(alpha: dark ? 0.31 : 0.13)
                              : dark
                              ? const Color(0x397E7E8C)
                              : CupertinoColors.systemGrey6.resolveFrom(
                                  context,
                                ),
                          border: Border.all(
                            color: selected
                                ? accent
                                : dark
                                ? const Color(0x36FFFFFF)
                                : const Color(0x1F000000),
                          ),
                        ),
                        child: Center(
                          widthFactor: 1,
                          child: Text(
                            option.label,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: selected && !dark
                                  ? accent
                                  : CupertinoColors.label.resolveFrom(context),
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                }

                if (constraints.maxWidth < scaled * 20 + 2 * AppSpacing.xs) {
                  return Wrap(
                    spacing: AppSpacing.xs,
                    runSpacing: AppSpacing.xxs,
                    children: [
                      for (final option in HomeSource.values) pill(option),
                    ],
                  );
                }
                return Row(
                  children: [
                    for (final option in HomeSource.values) ...[
                      if (option != HomeSource.all)
                        const SizedBox(width: AppSpacing.xs),
                      Expanded(
                        flex: option == HomeSource.all ? 9 : 11,
                        child: pill(option, fill: true),
                      ),
                    ],
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _ContinueListening extends ConsumerWidget {
  const _ContinueListening({required this.source});

  final HomeSource source;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entry = ref.watch(continueListeningProvider(source));
    if (entry == null) {
      return const SliverToBoxAdapter(child: SizedBox.shrink());
    }

    return SliverMainAxisGroup(
      slivers: [
        const SliverToBoxAdapter(
          child: HomeSectionHeader(title: 'Continue Listening'),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: AppSpacing.horizontalLg,
            child: ContinueListeningCard(
              track: entry.track,
              savedPosition: entry.resumePosition,
              sourceLabel: HomeSource.labelFor(entry.track),
            ),
          ),
        ),
      ],
    );
  }
}

class _RecentlyPlayed extends ConsumerWidget {
  const _RecentlyPlayed({super.key, required this.source});

  final HomeSource source;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final history = ref.watch(playbackHistoryProvider);
    final tracks = historyTracks(ref.watch(homeHistoryProvider(source)) ?? []);
    final showSource = source == HomeSource.all;
    return SliverMainAxisGroup(
      slivers: [
        SliverToBoxAdapter(
          child: HomeSectionHeader(
            title: 'Recently Played',
            onSeeAll: tracks.isEmpty
                ? null
                : () => Navigator.of(context).push(
                    CupertinoPageRoute<void>(
                      builder: (_) => HomeTrackListPage.history(source: source),
                    ),
                  ),
          ),
        ),
        if (history.isLoading && !history.hasValue)
          const SliverToBoxAdapter(
            child: HomeStatus(
              message: 'Loading listening history…',
              loading: true,
            ),
          )
        else if (tracks.isEmpty && !history.hasError)
          const SliverToBoxAdapter(
            child: HomeStatus(message: 'No listening history yet'),
          ),
        if (history.hasError)
          SliverToBoxAdapter(
            child: HomeStatus(
              message: 'Could not load listening history',
              action: 'Retry',
              onPressed: () => ref.invalidate(playbackHistoryProvider),
            ),
          ),
        if (tracks.isNotEmpty)
          if (source == HomeSource.youtube)
            HomeTrackSliver(tracks: tracks, previewLimit: 2)
          else
            SliverToBoxAdapter(
              child: HomeArtworkShelf(
                itemCount: tracks.length,
                itemBuilder: (context, index, width) {
                  final track = tracks[index];
                  return HomeArtworkCard.fromTrack(
                    key: ValueKey(track.id),
                    track: track,
                    width: width,
                    subtitle: showSource ? HomeSource.labelFor(track) : null,
                    onTap: () => playHomeTrack(ref, tracks, index),
                  );
                },
              ),
            ),
      ],
    );
  }
}
