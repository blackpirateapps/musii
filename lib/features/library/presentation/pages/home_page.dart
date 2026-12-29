import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/bootstrap/providers.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../playback/presentation/widgets/mini_player.dart';
import '../providers/home_feed_provider.dart';
import '../widgets/continue_listening_card.dart';
import '../widgets/home_account_button.dart';
import '../widgets/home_artwork_card.dart';
import '../widgets/home_discovery.dart';
import '../widgets/home_drive_setup.dart';
import '../widgets/home_drive_shelves.dart';
import '../widgets/home_jam_card.dart';
import '../widgets/home_sections.dart';
import '../widgets/home_surfaces.dart';
import '../widgets/home_youtube_sections.dart';
import 'home_track_list_page.dart';
import '../widgets/track_selection.dart';

class HomePage extends ConsumerStatefulWidget {
  const HomePage({super.key});

  @override
  ConsumerState<HomePage> createState() => _HomePageState();
}

class _HomePageState extends ConsumerState<HomePage>
    with WidgetsBindingObserver {
  final _scroll = ScrollController();
  late String _region = _catalogRegion(
    WidgetsBinding.instance.platformDispatcher.locales,
  );

  static String _catalogRegion(List<Locale>? locales) {
    final country = locales?.firstOrNull?.countryCode?.toUpperCase();
    return country != null && RegExp(r'^[A-Z]{2}$').hasMatch(country)
        ? country
        : 'US';
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeLocales(List<Locale>? locales) {
    final region = _catalogRegion(locales);
    if (_region != region) setState(() => _region = region);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    final account = ref.read(activeYouTubeMusicAccountProvider);
    await Future.wait<void>([
      refreshHomeDiscovery(ref, _region),
      if (account != null)
        ref
            .refresh(youtubeMusicMixesProvider(account).future)
            .then<void>((_) {}, onError: (Object _) {}),
      if (account != null)
        ref
            .refresh(
              youtubeMusicCommunityPlaylistsProvider((account, _region)).future,
            )
            .then<void>((_) {}, onError: (Object _) {}),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final source = ref.watch(homeSourceProvider);
    ref.listen(homeSourceProvider, (_, _) {
      if (_scroll.hasClients) _scroll.jumpTo(0);
    });
    final dark = CupertinoTheme.brightnessOf(context) == Brightness.dark;
    final hasMiniPlayer = ref.watch(
      playerStateProvider.select((state) => state.value?.currentTrack != null),
    );
    final showPublic = source != HomeSource.drive;
    final showDrive = source != HomeSource.youtube;
    final bottom = MiniPlayer.bottomClearance(context, hasTrack: hasMiniPlayer);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarIconBrightness: dark ? Brightness.light : Brightness.dark,
        statusBarBrightness: dark ? Brightness.dark : Brightness.light,
      ),
      child: CupertinoPageScaffold(
        child: Stack(
          children: [
            const Positioned.fill(child: HomeBackdrop()),
            SafeArea(
              top: false,
              bottom: false,
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 640),
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final top = MediaQuery.paddingOf(context).top;
                      final greeting = AppGreeting.getGreeting();
                      final greetingStyle = TextStyle(
                        fontSize: 33,
                        height: 1.08,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.8,
                        color: CupertinoColors.label.resolveFrom(context),
                      );
                      final measure =
                          TextPainter(
                            text: TextSpan(
                              text: greeting,
                              style: greetingStyle,
                            ),
                            textDirection: Directionality.of(context),
                            textScaler: MediaQuery.textScalerOf(context),
                          )..layout(
                            maxWidth: (constraints.maxWidth - 96).clamp(
                              0,
                              double.infinity,
                            ),
                          );
                      final expanded = measure.height + 20;
                      measure.dispose();
                      final compact =
                          MediaQuery.textScalerOf(context).scale(19) * 1.2 + 12;
                      final collapsedHeight = compact.clamp(
                        56.0,
                        double.infinity,
                      );
                      return CustomScrollView(
                        key: const PageStorageKey('musii_home'),
                        controller: _scroll,
                        primary: false,
                        physics: const BouncingScrollPhysics(
                          parent: AlwaysScrollableScrollPhysics(),
                        ),
                        slivers: [
                          SliverPersistentHeader(
                            pinned: true,
                            delegate: _HomeHeader(
                              source: source,
                              top: top,
                              expanded: expanded.clamp(
                                collapsedHeight + 12,
                                double.infinity,
                              ),
                              collapsed: collapsedHeight,
                              greeting: greeting,
                              greetingStyle: greetingStyle,
                            ),
                          ),
                          if (showPublic)
                            CupertinoSliverRefreshControl(onRefresh: _refresh),
                          SliverToBoxAdapter(
                            child: _SourcePills(source: source),
                          ),
                          const SliverToBoxAdapter(child: HomeJamCard()),
                          _ContinueListening(source: source),
                          _RecentlyPlayed(
                            key: ValueKey(source),
                            source: source,
                          ),
                          if (showPublic) const HomeYouTubeMixes(),
                          HomeLibrarySongs(
                            source: source,
                            title: 'Favorites',
                            provider: favoriteTracksProvider,
                          ),
                          if (showDrive) const HomeDriveShelves(),
                          if (showPublic) ...[
                            HomeDiscovery(
                              key: ValueKey(_region),
                              region: _region,
                            ),
                            HomeYouTubeCommunityPlaylists(region: _region),
                            SliverToBoxAdapter(
                              child: HomeYouTubeAccount(
                                showLibrary: source == HomeSource.youtube,
                              ),
                            ),
                          ],
                          if (showDrive)
                            const SliverToBoxAdapter(child: HomeDriveSetup()),
                          SliverToBoxAdapter(child: SizedBox(height: bottom)),
                        ],
                      ).withTrackSelection(scopeId: source);
                    },
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HomeHeader extends SliverPersistentHeaderDelegate {
  _HomeHeader({
    required this.source,
    required this.top,
    required this.expanded,
    required this.collapsed,
    required this.greeting,
    required this.greetingStyle,
  });

  final HomeSource source;
  final double top;
  final double expanded;
  final double collapsed;
  final String greeting;
  final TextStyle greetingStyle;

  @override
  double get maxExtent => top + expanded;

  @override
  double get minExtent => top + collapsed;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    final compact =
        shrinkOffset > 0 && shrinkOffset >= expanded - collapsed - 1;
    return Stack(
      fit: StackFit.expand,
      children: [
        if (compact || overlapsContent) const ClipRect(child: HomeBackdrop()),
        Padding(
          padding: EdgeInsets.fromLTRB(AppSpacing.lg, top, AppSpacing.lg, 0),
          child: Row(
            children: [
              if (compact) const SizedBox(width: 48 + AppSpacing.xs),
              Expanded(
                child: Semantics(
                  header: true,
                  child: compact
                      ? const Text(
                          'Home',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w700,
                          ),
                        )
                      : ClipRect(
                          child: OverflowBox(
                            alignment: AlignmentDirectional.centerStart,
                            maxHeight: expanded,
                            child: Text(greeting, style: greetingStyle),
                          ),
                        ),
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              HomeAccountButton(source: source),
            ],
          ),
        ),
      ],
    );
  }

  @override
  bool shouldRebuild(_HomeHeader oldDelegate) =>
      source != oldDelegate.source ||
      top != oldDelegate.top ||
      expanded != oldDelegate.expanded ||
      collapsed != oldDelegate.collapsed ||
      greeting != oldDelegate.greeting ||
      greetingStyle != oldDelegate.greetingStyle;
}

class _SourcePills extends ConsumerWidget {
  const _SourcePills({required this.source});

  final HomeSource source;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dark = CupertinoTheme.brightnessOf(context) == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final scaled = MediaQuery.textScalerOf(context).scale(14);
          final fits = constraints.maxWidth >= scaled * 23 + AppSpacing.lg * 2;
          Widget pill(HomeSource option) {
            final selected = option == source;
            final accent = homeActionColor(context);
            return Semantics(
              selected: selected,
              child: CupertinoButton(
                minimumSize: const Size.square(48),
                padding: EdgeInsets.zero,
                onPressed: () {
                  FocusScope.of(context).unfocus();
                  ref.read(homeSourceProvider.notifier).select(option);
                },
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(AppRadii.circular),
                    color: selected
                        ? accent.withValues(alpha: dark ? 0.23 : 0.09)
                        : dark
                        ? const Color(0x397E7E8C)
                        : const Color(0x47E9E3EC),
                    border: Border.all(
                      color: selected
                          ? accent
                          : dark
                          ? const Color(0x46FFFFFF)
                          : const Color(0x38000000),
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.sm,
                      vertical: 7,
                    ),
                    child: Center(
                      widthFactor: fits ? null : 1,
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
              ),
            );
          }

          final row = Row(
            children: [
              for (final option in HomeSource.values) ...[
                if (option != HomeSource.all)
                  const SizedBox(width: AppSpacing.xs),
                if (fits)
                  Expanded(
                    flex: option == HomeSource.all ? 9 : 12,
                    child: pill(option),
                  )
                else
                  pill(option),
              ],
            ],
          );
          return fits
              ? Padding(padding: AppSpacing.horizontalLg, child: row)
              : SingleChildScrollView(
                  padding: AppSpacing.horizontalLg,
                  scrollDirection: Axis.horizontal,
                  child: row,
                );
        },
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
    final tracks = historyTracks(ref.watch(homeHistoryProvider(source)) ?? []);
    if (tracks.isEmpty) {
      return const SliverToBoxAdapter(child: SizedBox.shrink());
    }
    return SliverMainAxisGroup(
      slivers: [
        SliverToBoxAdapter(
          child: HomeSectionHeader(
            title: 'Recently Played',
            onSeeAll: () => Navigator.of(context).push(
              CupertinoPageRoute<void>(
                builder: (_) => HomeTrackListPage.history(source: source),
              ),
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: HomeArtworkShelf(
            itemCount: tracks.length.clamp(0, 3),
            itemBuilder: (context, index, width) {
              final track = tracks[index];
              return HomeArtworkCard.fromTrack(
                key: ValueKey(track.id),
                track: track,
                width: width,
                subtitle: source == HomeSource.all
                    ? HomeSource.labelFor(track)
                    : null,
                onTap: () => playHomeTrack(ref, tracks, index),
              );
            },
          ),
        ),
      ],
    );
  }
}
