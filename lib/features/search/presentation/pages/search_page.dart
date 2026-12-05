import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/bootstrap/providers.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../library/presentation/widgets/empty_state.dart';
import '../../../youtube_music/domain/youtube_music_collection.dart';
import '../../../youtube_music/presentation/youtube_music_link_page.dart';
import '../../../youtube_music/presentation/youtube_music_search_provider.dart';
import '../widgets/search_sections.dart';

const _filters = [
  YouTubeMusicCategory.songs,
  YouTubeMusicCategory.albums,
  YouTubeMusicCategory.artists,
];

class SearchPage extends ConsumerStatefulWidget {
  const SearchPage({super.key});

  @override
  ConsumerState<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends ConsumerState<SearchPage> {
  late final _searchController = TextEditingController(text: _input);
  final _scroll = ScrollController();
  late String _input = ref.read(searchQueryStateProvider);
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
    final selected = Set.of(_filtersSelected);
    final filters = await showCupertinoModalPopup<Set<YouTubeMusicCategory>>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setSheetState) => CupertinoActionSheet(
          title: const Text('Filters'),
          actions: [
            for (final category in _filters)
              CupertinoActionSheetAction(
                onPressed: () => setSheetState(() {
                  if (!selected.add(category)) selected.remove(category);
                }),
                child: Semantics(
                  selected: selected.contains(category),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(category.label),
                      if (selected.contains(category)) ...[
                        const SizedBox(width: AppSpacing.xs),
                        const Icon(CupertinoIcons.check_mark, size: 18),
                      ],
                    ],
                  ),
                ),
              ),
            if (selected.isNotEmpty)
              CupertinoActionSheetAction(
                onPressed: () => setSheetState(selected.clear),
                child: const Text('Clear Filters'),
              ),
          ],
          cancelButton: CupertinoActionSheetAction(
            isDefaultAction: true,
            onPressed: () => Navigator.pop(context, selected),
            child: const Text('Done'),
          ),
        ),
      ),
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
              preferredSize: const Size.fromHeight(60),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  0,
                  AppSpacing.md,
                  AppSpacing.xs,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: CupertinoSearchTextField(
                        controller: _searchController,
                        placeholder: 'Songs, albums, artists',
                        onChanged: _changed,
                        onSubmitted: _submit,
                        autocorrect: false,
                        smartQuotesType: SmartQuotesType.disabled,
                      ),
                    ),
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
                                : theme.primaryColor.withValues(alpha: 0.15),
                            borderRadius: AppRadii.smallRadius,
                          ),
                          child: Row(
                            children: [
                              Icon(
                                CupertinoIcons.slider_horizontal_3,
                                color: filterCount == 0
                                    ? CupertinoColors.label.resolveFrom(context)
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
                ),
              ),
            ),
          ),
          if (searchReady)
            _Results(query: query, filters: _filtersSelected)
          else if (_input.isNotEmpty)
            const _Progress(),
          const SliverToBoxAdapter(child: SizedBox(height: AppSpacing.md)),
        ],
      ),
    );
  }
}

class _Results extends ConsumerWidget {
  const _Results({required this.query, required this.filters});

  final String query;
  final Set<YouTubeMusicCategory> filters;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final driveConnected = ref.watch(
      currentUserProvider.select((user) => user.value != null),
    );
    final categories = [
      for (final category in YouTubeMusicCategory.values)
        if (filters.isEmpty || filters.contains(category)) category,
    ];
    final drive = driveConnected ? ref.watch(searchResultsProvider) : null;
    final driveResults = drive?.asData?.value;
    final local = [
      if (driveResults != null)
        for (final category in categories)
          if (SearchSection.drive(category, driveResults) case final section
              when section.count > 0)
            section,
    ];
    final remote = {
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
    final hasResults = local.isNotEmpty || youtube.isNotEmpty;

    return SliverMainAxisGroup(
      slivers: [
        if (local.isNotEmpty || drive?.hasError == true) ...[
          const SliverToBoxAdapter(child: SearchSourceHeading('Google Drive')),
          ...buildSearchSections(
            context,
            source: 'Google Drive',
            query: query,
            sections: local,
            showTopResult: filters.isEmpty,
          ),
          if (drive?.hasError == true)
            _retry('Google Drive search is unavailable', () {
              ref.invalidate(searchResultsProvider);
            }),
        ],
        if (drive?.isLoading == true) const _Progress(),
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
            drive?.isLoading != true &&
            !remoteLoading &&
            drive?.hasError != true &&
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
