import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/bootstrap/providers.dart';
import '../../../core/error/failures.dart';
import '../../library/presentation/widgets/empty_state.dart';
import '../../library/presentation/widgets/home_collection_page.dart';
import '../domain/youtube_music_account.dart';
import '../domain/youtube_music_collection.dart';
import 'youtube_music_account_tile.dart';
import 'youtube_music_catalog_widgets.dart';

class YouTubeHomePlaylistsPage extends ConsumerStatefulWidget {
  const YouTubeHomePlaylistsPage.mixes({
    super.key,
    required this.account,
    required this.initial,
    required this.nextPage,
  }) : region = null;

  const YouTubeHomePlaylistsPage.community({
    super.key,
    required this.account,
    required String this.region,
    required this.initial,
    required this.nextPage,
  });

  static const communityTitle = 'Trending Community Playlists';

  final YouTubeMusicAccount account;
  final String? region;
  final List<YouTubeMusicCollection> initial;
  final String? nextPage;

  @override
  ConsumerState<YouTubeHomePlaylistsPage> createState() =>
      _YouTubeHomePlaylistsPageState();
}

class _YouTubeHomePlaylistsPageState
    extends ConsumerState<YouTubeHomePlaylistsPage> {
  late final _items = {for (final item in widget.initial) item.browseId: item};
  late String? _nextPage = widget.nextPage;
  final _usedContinuations = <String>{};
  bool _loading = false;
  Object? _error;

  Future<void> _loadMore() async {
    final token = _nextPage;
    if (_loading || token == null) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final repository = ref.read(youtubeMusicRepositoryProvider);
      final region = widget.region;
      final page = region == null
          ? await repository.browseMixes(widget.account, nextPage: token)
          : await repository.browseCommunityPlaylists(
              widget.account,
              region,
              nextPage: token,
            );
      if (!mounted) return;
      setState(() {
        final items = youtubeMusicPlaylists(
          page.sections.expand((section) => section.collections),
        );
        for (final item in items) {
          _items.putIfAbsent(item.browseId, () => item);
        }
        _usedContinuations.add(token);
        _nextPage = _usedContinuations.contains(page.nextPage)
            ? null
            : page.nextPage;
      });
    } catch (error) {
      if (!mounted) return;
      if (error is AuthenticationFailure) {
        ref
            .read(youtubeMusicExpiredAccountProvider.notifier)
            .expire(widget.account);
      }
      setState(() => _error = error);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _open(BuildContext context, YouTubeMusicCollection playlist) {
    openYouTubeMusicCollection(context, playlist, account: widget.account);
  }

  @override
  Widget build(BuildContext context) {
    final account = ref.watch(activeYouTubeMusicAccountProvider);
    final mixes = widget.region == null;
    return HomeCollectionPage(
      title: mixes ? 'Mixes for You' : YouTubeHomePlaylistsPage.communityTitle,
      slivers: [
        if (!identical(account, widget.account))
          SliverToBoxAdapter(
            child: account == null
                ? const YouTubeMusicAccountTile()
                : const EmptyState(
                    icon: CupertinoIcons.person_crop_circle,
                    title: 'YouTube Music account changed',
                    subtitle: 'Open the collection again from Home.',
                  ),
          )
        else ...[
          if (mixes)
            HomeCollectionGrid(
              collections: _items.values.toList(),
              onOpen: _open,
            )
          else
            HomePlaylistList(playlists: _items.values.toList(), onOpen: _open),
          if (_error case final error?)
            SliverToBoxAdapter(
              child: EmptyState(
                icon: CupertinoIcons.exclamationmark_circle,
                title: mixes
                    ? 'Could not load more mixes'
                    : 'Could not load more community playlists',
                subtitle: youtubeMusicErrorMessage(error),
                actionLabel: 'Retry',
                onAction: _loadMore,
              ),
            )
          else if (_nextPage != null)
            SliverToBoxAdapter(
              child: Center(
                child: CupertinoButton(
                  minimumSize: const Size.square(48),
                  onPressed: _loading ? null : _loadMore,
                  child: _loading
                      ? const CupertinoActivityIndicator()
                      : const Text('Load More'),
                ),
              ),
            )
          else if (_items.isEmpty)
            SliverToBoxAdapter(
              child: EmptyState(
                icon: CupertinoIcons.music_note_2,
                title: mixes
                    ? 'No mixes available'
                    : 'No community playlists available',
              ),
            ),
        ],
      ],
    );
  }
}
