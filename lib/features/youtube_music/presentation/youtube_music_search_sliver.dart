import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_constants.dart';
import '../../library/presentation/widgets/empty_state.dart';
import '../domain/youtube_music_collection.dart';
import 'youtube_music_catalog_widgets.dart';
import 'youtube_music_search_provider.dart';

class YouTubeMusicSearchSliver extends StatefulWidget {
  const YouTubeMusicSearchSliver({
    super.key,
    required this.initialQuery,
    required this.initialCategory,
  });

  final String initialQuery;
  final YouTubeMusicCategory initialCategory;

  @override
  State<YouTubeMusicSearchSliver> createState() =>
      _YouTubeMusicSearchSliverState();
}

class _YouTubeMusicSearchSliverState extends State<YouTubeMusicSearchSliver> {
  late final _controller = TextEditingController(text: widget.initialQuery);
  late String _query = widget.initialQuery.trim();
  Timer? _debounce;

  void _onChanged(String text) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 280), () {
      setState(() => _query = text.trim());
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SliverMainAxisGroup(
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: AppSpacing.edgeInsetsMd,
            child: CupertinoSearchTextField(
              controller: _controller,
              placeholder: 'Search ${widget.initialCategory.label}',
              onChanged: _onChanged,
            ),
          ),
        ),
        if (_query.isNotEmpty)
          YouTubeMusicSearchResultsSliver(
            search: (_query, widget.initialCategory),
          ),
        const SliverToBoxAdapter(child: SizedBox(height: AppSpacing.md)),
      ],
    );
  }
}

class YouTubeMusicSearchResultsSliver extends ConsumerWidget {
  const YouTubeMusicSearchResultsSliver({super.key, required this.search});

  final YouTubeMusicSearch search;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = youtubeMusicSearchProvider(search);
    final (_, category) = search;
    final state = ref.watch(provider);
    return state.when(
      loading: () => const _SearchProgress(),
      error: (error, _) => SliverToBoxAdapter(
        child: EmptyState(
          icon: CupertinoIcons.exclamationmark_circle,
          title: 'Search unavailable',
          subtitle: youtubeMusicErrorMessage(error),
          actionLabel: 'Retry',
          onAction: () => ref.invalidate(provider),
        ),
      ),
      data: (results) {
        if (results.tracks.isEmpty &&
            results.collections.isEmpty &&
            results.nextPage == null) {
          return const SliverToBoxAdapter(
            child: EmptyState(
              icon: CupertinoIcons.search,
              title: 'No Results',
              subtitle: 'Try a different search.',
            ),
          );
        }
        return SliverMainAxisGroup(
          slivers: [
            if (category == YouTubeMusicCategory.songs)
              YouTubeMusicTrackSliver(tracks: results.tracks)
            else
              YouTubeMusicCollectionSliver(collections: results.collections),
            if (results.loadingMore)
              const _SearchProgress()
            else if (results.nextPage != null)
              SliverToBoxAdapter(
                child: Column(
                  children: [
                    if (results.pageError case final error?)
                      Text(youtubeMusicErrorMessage(error)),
                    CupertinoButton(
                      onPressed: ref.read(provider.notifier).loadMore,
                      child: Text(
                        results.pageError == null
                            ? 'Load More ${category.label}'
                            : 'Retry',
                      ),
                    ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}

class _SearchProgress extends StatelessWidget {
  const _SearchProgress();

  @override
  Widget build(BuildContext context) => const SliverToBoxAdapter(
    child: Padding(
      padding: AppSpacing.edgeInsetsLg,
      child: Center(child: CupertinoActivityIndicator()),
    ),
  );
}
