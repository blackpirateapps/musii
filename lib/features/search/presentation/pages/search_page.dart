import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/bootstrap/providers.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../library/presentation/widgets/empty_state.dart';
import '../../../youtube_music/domain/youtube_music_collection.dart';
import '../../../youtube_music/presentation/youtube_music_link_page.dart';
import '../../../youtube_music/presentation/youtube_music_search_provider.dart';
import '../../data/repositories/search_repository_impl.dart';
import '../widgets/search_explore.dart';
import '../widgets/search_filters_sheet.dart';
import '../widgets/search_sections.dart';
import '../../../library/presentation/widgets/track_selection.dart';

enum _SearchScope {
  all('All'),
  drive('Google Drive'),
  youtube('YouTube Music'),
  downloaded('Downloaded');

  const _SearchScope(this.label);
  final String label;
}

class SearchPage extends ConsumerStatefulWidget {
  const SearchPage({super.key});

  @override
  ConsumerState<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends ConsumerState<SearchPage> {
  late final _searchController = TextEditingController(text: _input);
  final _scroll = ScrollController();
  late String _input = ref.read(searchQueryStateProvider);
  var _scope = _SearchScope.all;
  var _filtersSelected = <YouTubeMusicCategory>{};
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _changed(String value) {
    _debounce?.cancel();
    setState(() => _input = value.trim());
    _scrollToTop();
    if (_input.isEmpty) {
      _submit(value);
    } else {
      _debounce = Timer(
        const Duration(milliseconds: 280),
        () => _submit(value),
      );
    }
  }

  void _submit(String value) {
    _debounce?.cancel();
    ref.read(searchQueryStateProvider.notifier).state = value.trim();
  }

  void _scrollToTop() {
    if (_scroll.hasClients && _scroll.offset > 0) _scroll.jumpTo(0);
  }

  Future<void> _openFilters() async {
    FocusScope.of(context).unfocus();
    final filters = await showCupertinoModalPopup<Set<YouTubeMusicCategory>>(
      context: context,
      builder: (_) => SearchFiltersSheet(initial: _filtersSelected),
    );
    if (!mounted || filters == null) return;
    setState(() => _filtersSelected = filters);
    _scrollToTop();
  }

  void _openLink() {
    FocusScope.of(context).unfocus();
    Navigator.of(context).push(
      CupertinoPageRoute<void>(builder: (_) => const YouTubeMusicLinkPage()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final query = ref.watch(searchQueryStateProvider);
    final searchReady = _input.isNotEmpty && _input == query;
    final filterCount = _filtersSelected.length;
    final theme = CupertinoTheme.of(context);
    final showFilters = _scope != _SearchScope.downloaded;
    final scopeHeight = MediaQuery.textScalerOf(context).scale(14) + 30;

    return CupertinoPageScaffold(
      child: CustomScrollView(
        controller: _scroll,
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        slivers: [
          CupertinoSliverNavigationBar(
            largeTitle: const Text('Search'),
            alwaysShowMiddle: false,
            border: null,
            trailing: Semantics(
              label: 'Play a YouTube Music Link',
              child: CupertinoButton(
                padding: EdgeInsets.zero,
                onPressed: _openLink,
                child: const Icon(CupertinoIcons.link, size: 23),
              ),
            ),
            bottomMode: NavigationBarBottomMode.always,
            bottom: PreferredSize(
              preferredSize: Size.fromHeight(60 + scopeHeight),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  0,
                  AppSpacing.md,
                  AppSpacing.xs,
                ),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: CupertinoSearchTextField(
                            controller: _searchController,
                            placeholder: _scope == _SearchScope.downloaded
                                ? 'Search downloaded songs'
                                : 'Songs, albums, artists',
                            onChanged: _changed,
                            onSubmitted: _submit,
                            autocorrect: false,
                            smartQuotesType: SmartQuotesType.disabled,
                          ),
                        ),
                        if (showFilters) ...[
                          const SizedBox(width: AppSpacing.xs),
                          CupertinoButton(
                            padding: EdgeInsets.zero,
                            onPressed: _openFilters,
                            child: Semantics(
                              label: filterCount == 0
                                  ? 'Filters'
                                  : 'Filters, $filterCount active',
                              excludeSemantics: true,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: AppSpacing.sm,
                                  vertical: AppSpacing.xs,
                                ),
                                decoration: BoxDecoration(
                                  color: filterCount == 0
                                      ? CupertinoColors.tertiarySystemFill
                                            .resolveFrom(context)
                                      : theme.primaryColor.withValues(
                                          alpha: 0.15,
                                        ),
                                  borderRadius: BorderRadius.circular(
                                    AppRadii.circular,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      CupertinoIcons.slider_horizontal_3,
                                      color: filterCount == 0
                                          ? CupertinoColors.label.resolveFrom(
                                              context,
                                            )
                                          : theme.primaryColor,
                                      size: 21,
                                    ),
                                    if (filterCount > 0) ...[
                                      const SizedBox(width: AppSpacing.xxs),
                                      Text('$filterCount'),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    SizedBox(
                      height: scopeHeight,
                      child: Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            spacing: AppSpacing.xxs,
                            children: [
                              for (final scope in _SearchScope.values)
                                _ScopeButton(
                                  label: scope.label,
                                  selected: scope == _scope,
                                  onPressed: () {
                                    if (_scope == scope) return;
                                    setState(() => _scope = scope);
                                    _scrollToTop();
                                  },
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (searchReady)
            _Results(query: query, filters: _filtersSelected, scope: _scope)
          else if (_input.isNotEmpty)
            const _Progress()
          else
            const SearchExplore(),
          const SliverToBoxAdapter(child: SizedBox(height: AppSpacing.md)),
        ],
      ).withTrackSelection(scopeId: (_input, _scope, _filtersSelected)),
    );
  }
}

class _ScopeButton extends StatelessWidget {
  const _ScopeButton({
    required this.label,
    required this.selected,
    required this.onPressed,
  });

  final String label;
  final bool selected;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final tint = CupertinoTheme.of(context).primaryColor;
    return Semantics(
      selected: selected,
      child: CupertinoButton(
        minimumSize: const Size(44, 44),
        padding: EdgeInsets.zero,
        onPressed: onPressed,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: ShapeDecoration(
            shape: const StadiumBorder(),
            color: selected
                ? tint.withValues(alpha: 0.16)
                : CupertinoColors.tertiarySystemFill.resolveFrom(context),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 14,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: selected
                  ? tint
                  : CupertinoColors.label.resolveFrom(context),
            ),
          ),
        ),
      ),
    );
  }
}

class _Results extends ConsumerWidget {
  const _Results({
    required this.query,
    required this.filters,
    required this.scope,
  });

  final String query;
  final Set<YouTubeMusicCategory> filters;
  final _SearchScope scope;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final driveEnabled =
        scope == _SearchScope.drive ||
        (scope == _SearchScope.all &&
            ref.watch(
              currentUserProvider.select((user) => user.value != null),
            ));
    final youtubeEnabled =
        scope == _SearchScope.all || scope == _SearchScope.youtube;
    final downloads = scope == _SearchScope.downloaded
        ? ref.watch(allTracksProvider(null))
        : null;
    final downloaded = downloads?.value == null
        ? null
        : SearchSection.downloaded(query, downloads!.value!);
    final categories = [
      for (final category in YouTubeMusicCategory.values)
        if (filters.isEmpty || filters.contains(category)) category,
    ];
    final drive = driveEnabled ? ref.watch(searchResultsProvider) : null;
    final drivePlaylists =
        scope == _SearchScope.drive &&
            categories.contains(YouTubeMusicCategory.playlists)
        ? ref.watch(drivePlaylistsProvider)
        : null;
    final drivePlaylistIds = drivePlaylists?.value
        ?.map((playlist) => playlist.id)
        .toSet();
    final driveResults = drive?.asData?.value;
    final local = [
      if (driveResults != null)
        for (final category in categories)
          if (SearchSection.drive(
                category,
                category == YouTubeMusicCategory.playlists &&
                        scope == _SearchScope.drive
                    ? SearchResults(
                        playlists: driveResults.playlists
                            .where(
                              (playlist) =>
                                  drivePlaylistIds?.contains(playlist.id) ??
                                  false,
                            )
                            .toList(),
                      )
                    : driveResults,
              )
              case final section when section.count > 0)
            section,
    ];
    final remote = {
      if (youtubeEnabled)
        for (final category in categories)
          (query, category): ref.watch(
            youtubeMusicSearchProvider((query, category)),
          ),
    };
    final youtube = [
      for (final entry in remote.entries)
        if (entry.value.asData?.value case final page?)
          if (SearchSection.youtube(entry.key, page) case final section
              when section.count > 0 || page.nextPage != null)
            section,
    ];
    final failed = [
      for (final entry in remote.entries)
        if (entry.value.hasError) entry.key,
    ];
    final remoteLoading = remote.values.any((value) => value.isLoading);
    final hasDownloads = downloaded != null && downloaded.count > 0;
    final hasResults = local.isNotEmpty || youtube.isNotEmpty || hasDownloads;
    final driveError =
        drive?.hasError == true || drivePlaylists?.hasError == true;
    final driveLoading =
        drive?.isLoading == true || drivePlaylists?.isLoading == true;

    return SliverMainAxisGroup(
      slivers: [
        if (hasDownloads)
          ...buildSearchSections(
            context,
            source: 'Downloaded',
            query: query,
            sections: [downloaded],
            showTopResult: true,
          ),
        if (downloads?.isLoading == true) const _Progress(),
        if (downloads?.hasError == true)
          _retry('Downloaded songs are unavailable', () {
            ref.invalidate(allTracksProvider(null));
          }),
        if (local.isNotEmpty || driveError) ...[
          const SliverToBoxAdapter(child: SearchSourceHeading('Google Drive')),
          ...buildSearchSections(
            context,
            source: 'Google Drive',
            query: query,
            sections: local,
            showTopResult: filters.isEmpty,
          ),
          if (driveError)
            _retry('Google Drive search is unavailable', () {
              ref.invalidate(searchResultsProvider);
              if (drivePlaylists != null) {
                ref.invalidate(drivePlaylistsProvider);
              }
            }),
        ],
        if (driveLoading) const _Progress(),
        if (youtube.isNotEmpty || failed.isNotEmpty || remoteLoading) ...[
          const SliverToBoxAdapter(child: SearchSourceHeading('YouTube Music')),
          ...buildSearchSections(
            context,
            source: 'YouTube Music',
            query: query,
            sections: youtube,
            showTopResult: filters.isEmpty,
          ),
          if (remoteLoading) const _Progress(),
          if (failed.isNotEmpty)
            _retry(
              failed.length == remote.length
                  ? 'YouTube Music search is unavailable'
                  : 'Some YouTube Music results are unavailable',
              () {
                for (final search in failed) {
                  ref.invalidate(youtubeMusicSearchProvider(search));
                }
              },
            ),
        ],
        if (!hasResults &&
            !driveLoading &&
            !remoteLoading &&
            !driveError &&
            downloads?.isLoading != true &&
            downloads?.hasError != true &&
            failed.isEmpty)
          const SliverToBoxAdapter(
            child: EmptyState(
              icon: CupertinoIcons.search,
              title: 'No Results',
              subtitle: 'Try a different search or change the filters.',
            ),
          ),
      ],
    );
  }

  Widget _retry(String message, VoidCallback retry) => SliverToBoxAdapter(
    child: Padding(
      padding: AppSpacing.edgeInsetsMd,
      child: Column(
        children: [
          Text(message, textAlign: TextAlign.center),
          CupertinoButton(onPressed: retry, child: const Text('Retry')),
        ],
      ),
    ),
  );
}

class _Progress extends StatelessWidget {
  const _Progress();

  @override
  Widget build(BuildContext context) => const SliverToBoxAdapter(
    child: Padding(
      padding: AppSpacing.edgeInsetsLg,
      child: Center(child: CupertinoActivityIndicator()),
    ),
  );
}
