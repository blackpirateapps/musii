import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/bootstrap/providers.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/error/failures.dart';
import '../../cache/presentation/collection_download_button.dart';
import '../../cache/presentation/collection_downloads.dart';
import '../../favorites/domain/album_favorite.dart';
import '../../jam/presentation/jam_providers.dart';
import '../../library/domain/entities/music_entities.dart';
import '../../library/presentation/providers/library_feed_provider.dart';
import '../../library/presentation/widgets/album_artwork.dart';
import '../../library/presentation/widgets/album_detail_view.dart';
import '../../library/presentation/widgets/artist_collection_grid.dart';
import '../../library/presentation/widgets/artist_detail_view.dart';
import '../../library/presentation/widgets/empty_state.dart';
import '../../library/presentation/widgets/home_artwork_card.dart';
import '../../library/presentation/widgets/home_sections.dart';
import '../../library/presentation/widgets/song_row.dart';
import '../../library/presentation/widgets/track_overflow_sheet.dart';
import '../../playback/presentation/widgets/collection_queue_button.dart';
import '../data/youtube_music_repository.dart';
import '../data/youtube_music_client.dart';
import '../domain/youtube_music_account.dart';
import '../domain/youtube_music_collection.dart';
import '../../library/presentation/widgets/track_selection.dart';

String youtubeMusicErrorMessage(Object error) => error is AppFailure
    ? error.message
    : 'Could not load YouTube Music. Try again.';

class YouTubeMusicTrackSliver extends ConsumerStatefulWidget {
  const YouTubeMusicTrackSliver({
    super.key,
    required this.tracks,
    this.showPlayButton = false,
    this.visibleIndices,
    this.compact = false,
    this.ranks = const {},
    this.loadMoreForJam,
    this.queueAction,
  }) : horizontal = false;

  const YouTubeMusicTrackSliver.shelf({super.key, required this.tracks})
    : showPlayButton = false,
      visibleIndices = null,
      compact = false,
      ranks = const {},
      loadMoreForJam = null,
      queueAction = null,
      horizontal = true;

  final List<Track> tracks;
  final bool showPlayButton;
  final bool horizontal;
  final List<int>? visibleIndices;
  final bool compact;
  final Map<String, int> ranks;
  final Future<List<Track>> Function(int remaining)? loadMoreForJam;
  final Widget? queueAction;

  @override
  ConsumerState<YouTubeMusicTrackSliver> createState() =>
      _YouTubeMusicTrackSliverState();
}

class _YouTubeMusicTrackSliverState
    extends ConsumerState<YouTubeMusicTrackSliver> {
  int _playGeneration = 0;

  Future<void> _play(int index, {bool collection = false}) async {
    final tracks = widget.tracks;
    final generation = ++_playGeneration;
    try {
      final jam = ref.read(jamControllerProvider);
      if (jam?.joined == true) {
        final playback = ref.read(playbackRepositoryProvider);
        final loadMore = widget.loadMoreForJam;
        await Future.wait([
          ref
              .read(youtubeMusicRepositoryProvider)
              .saveTracks(collection ? tracks : [tracks[index]]),
          if (collection && loadMore != null)
            jam!.playCollection(tracks.sublist(index), loadMore: loadMore)
          else if (collection)
            playback.playCollection(tracks, startIndex: index, shuffle: false)
          else
            playback.playTrack(tracks[index]),
        ]);
        return;
      }
      await ref.read(youtubeMusicRepositoryProvider).saveTracks(tracks);
      if (!mounted || generation != _playGeneration) return;
      await ref
          .read(playbackRepositoryProvider)
          .playTrack(tracks[index], queue: tracks, queueIndex: index);
    } catch (error) {
      if (mounted && generation == _playGeneration) _showError(error);
    }
  }

  Future<void> _options(Track track) async {
    try {
      await ref.read(youtubeMusicRepositoryProvider).saveTracks([track]);
      if (!mounted) return;
      await showTrackActionSheet(
        context: context,
        track: track,
        ref: ref,
        trackContext: TrackActionContext.search,
      );
    } catch (error) {
      if (mounted) _showError(error);
    }
  }

  void _showError(Object error) {
    showCupertinoDialog<void>(
      context: context,
      builder: (context) => CupertinoAlertDialog(
        content: Text(youtubeMusicErrorMessage(error)),
        actions: [
          CupertinoDialogAction(
            onPressed: () => Navigator.pop(context),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.horizontal) {
      return SliverToBoxAdapter(
        child: HomeArtworkShelf(
          itemCount: widget.tracks.length,
          itemBuilder: (_, index, width) {
            final track = widget.tracks[index];
            return HomeArtworkCard.fromTrack(
              key: ValueKey(track.id),
              track: track,
              width: width,
              onTap: () => _play(index),
              onMore: () => _options(track),
            );
          },
        ),
      );
    }
    final (currentId, currentAlbum) = ref.watch(
      currentTrackDetailsProvider.select(
        (details) => (details.track?.id, details.album),
      ),
    );
    return SliverMainAxisGroup(
      slivers: [
        if (widget.showPlayButton && widget.tracks.isNotEmpty)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: CupertinoButton.filled(
                onPressed: () => _play(0, collection: true),
                child: const Text('Play'),
              ),
            ),
          ),
        if (widget.queueAction case final action?)
          SliverToBoxAdapter(child: Center(child: action)),
        SliverList.builder(
          itemCount: widget.visibleIndices?.length ?? widget.tracks.length,
          itemBuilder: (context, rowIndex) {
            final index = widget.visibleIndices?[rowIndex] ?? rowIndex;
            final track = widget.tracks[index];
            final isPlaying = track.id == currentId;
            final rank = widget.ranks[track.youtubeVideoId];
            final row = SongRow(
              track:
                  isPlaying && track.albumName == null && currentAlbum != null
                  ? track.copyWith(albumName: currentAlbum)
                  : track,
              selectionOccurrence: (this, index),
              isPlaying: isPlaying,
              compact: widget.compact,
              artworkSize: widget.compact ? 46 : 52,
              padding: widget.compact
                  ? EdgeInsetsDirectional.fromSTEB(
                      rank == null ? AppSpacing.md : AppSpacing.xxs,
                      AppSpacing.xxs,
                      AppSpacing.md,
                      AppSpacing.xxs,
                    )
                  : null,
              onTap: () => _play(index),
              onMore: () => _options(track),
            );
            if (rank == null) return row;
            return DecoratedBox(
              decoration: BoxDecoration(
                border: Border(
                  bottom: BorderSide(
                    color: CupertinoColors.separator.resolveFrom(context),
                    width: 0.5,
                  ),
                ),
              ),
              child: Row(
                children: [
                  Padding(
                    padding: const EdgeInsetsDirectional.only(
                      start: AppSpacing.md,
                    ),
                    child: Semantics(
                      label: 'Rank $rank',
                      excludeSemantics: true,
                      child: Text(
                        '$rank',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: CupertinoColors.secondaryLabel.resolveFrom(
                            context,
                          ),
                        ),
                      ),
                    ),
                  ),
                  Expanded(child: row),
                ],
              ),
            );
          },
        ),
      ],
    );
  }
}

class YouTubeMusicCollectionSliver extends StatelessWidget {
  const YouTubeMusicCollectionSliver({
    super.key,
    required this.collections,
    this.account,
    this.visibleIndices,
  });

  final List<YouTubeMusicCollection> collections;
  final YouTubeMusicAccount? account;
  final List<int>? visibleIndices;

  @override
  Widget build(BuildContext context) {
    return SliverList.builder(
      itemCount: visibleIndices?.length ?? collections.length,
      itemBuilder: (context, index) {
        final collection = collections[visibleIndices?[index] ?? index];
        final subtitle = collection.subtitle;
        return CupertinoListTile(
          key: ValueKey(('youtube', collection.category, collection.browseId)),
          leadingSize: 52,
          leading: AlbumArtwork(
            artworkUrl: collection.artworkUrl,
            title: collection.title,
            size: 52,
            borderRadius: collection.category == YouTubeMusicCategory.artists
                ? 26
                : 8,
          ),
          title: Text(collection.title),
          subtitle: subtitle == null ? null : Text(subtitle),
          trailing: const CupertinoListTileChevron(),
          onTap: () =>
              openYouTubeMusicCollection(context, collection, account: account),
        );
      },
    );
  }
}

void openYouTubeMusicCollection(
  BuildContext context,
  YouTubeMusicCollection collection, {
  YouTubeMusicAccount? account,
}) {
  Navigator.of(context).push(
    CupertinoPageRoute<void>(
      builder: (_) =>
          _YouTubeMusicCollectionPage(collection: collection, account: account),
    ),
  );
}

class _YouTubeMusicCollectionPage extends ConsumerStatefulWidget {
  const _YouTubeMusicCollectionPage({
    required this.collection,
    required this.account,
  });

  final YouTubeMusicCollection collection;
  final YouTubeMusicAccount? account;

  @override
  ConsumerState<_YouTubeMusicCollectionPage> createState() =>
      _CollectionPageState();
}

class _CollectionPageState extends ConsumerState<_YouTubeMusicCollectionPage> {
  List<YouTubeMusicSection> _sections = const [];
  List<Track> _albumTracks = const [];
  YouTubeAlbumHeader? _albumHeader;
  bool _albumLoaded = false;
  String? _nextPage;
  String? _error;
  bool _loading = false;
  bool _showAllArtistSongs = false;
  int _artistPlayRequest = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    final continuation = _nextPage;
    final collection = widget.collection;
    try {
      final repository = ref.read(youtubeMusicRepositoryProvider);
      if (collection.category == YouTubeMusicCategory.albums) {
        final page = await repository.browseAlbum(
          (
            browseId: collection.browseId,
            category: collection.category,
            title: _albumHeader?.title ?? collection.title,
            subtitle: collection.subtitle,
            artworkUrl: _albumHeader?.artworkUrl ?? collection.artworkUrl,
          ),
          nextPage: continuation,
          account: widget.account,
        );
        if (!mounted) return;
        setState(() {
          _albumLoaded = true;
          _albumHeader = page.header ?? _albumHeader;
          _albumTracks = [..._albumTracks, ...page.tracks];
          _nextPage = page.nextPage == continuation ? null : page.nextPage;
          _loading = false;
        });
      } else {
        final page = await repository.browseCollection(
          collection.browseId,
          nextPage: continuation,
          account: widget.account,
        );
        if (!mounted) return;
        setState(() {
          _sections = [..._sections, ...page.sections];
          _nextPage = page.nextPage == continuation ? null : page.nextPage;
          _loading = false;
        });
      }
    } catch (error) {
      if (!mounted) return;
      final account = widget.account;
      if (account != null && error is AuthenticationFailure) {
        ref.read(youtubeMusicExpiredAccountProvider.notifier).expire(account);
      }
      setState(() {
        _error = youtubeMusicErrorMessage(error);
        _loading = false;
      });
    }
  }

  Widget? _footer({required bool isEmpty}) {
    if (_loading) {
      return const Padding(
        padding: EdgeInsets.all(AppSpacing.lg),
        child: Center(child: CupertinoActivityIndicator()),
      );
    }
    if (_error case final error?) {
      return EmptyState(
        icon: CupertinoIcons.exclamationmark_circle,
        title: 'Could not load this collection',
        subtitle: error,
        actionLabel: 'Retry',
        onAction: _load,
      );
    }
    if (_nextPage != null) {
      return CupertinoButton(onPressed: _load, child: const Text('Load More'));
    }
    if (isEmpty) {
      return const EmptyState(
        icon: CupertinoIcons.music_note_2,
        title: 'No items available',
      );
    }
    return null;
  }

  Future<List<Track>> _loadAllTracks() async {
    final repository = ref.read(youtubeMusicRepositoryProvider);
    final account = widget.account;
    final collection = widget.collection;
    final header = _albumHeader;
    final tracks = <Track>[];
    final pages = <String>{};
    String? nextPage;
    do {
      if (collection.category == YouTubeMusicCategory.albums) {
        final page = await repository.browseAlbum(
          (
            browseId: collection.browseId,
            category: collection.category,
            title: header?.title ?? collection.title,
            subtitle: collection.subtitle,
            artworkUrl: header?.artworkUrl ?? collection.artworkUrl,
          ),
          nextPage: nextPage,
          account: account,
        );
        tracks.addAll(page.tracks);
        nextPage = page.nextPage;
      } else {
        final page = await repository.browseCollection(
          collection.browseId,
          nextPage: nextPage,
          account: account,
        );
        tracks.addAll(page.sections.expand((section) => section.tracks));
        nextPage = page.nextPage;
      }
      if (nextPage != null && !pages.add(nextPage)) {
        throw const CacheFailure('YouTube Music repeated a page. Try again.');
      }
    } while (nextPage != null);
    return tracks;
  }

  Future<List<Track>> Function(int remaining)? _playlistContinuationForJam() {
    final firstPage = _nextPage;
    if (firstPage == null) return null;
    final repository = ref.read(youtubeMusicRepositoryProvider);
    final account = widget.account;
    final browseId = widget.collection.browseId;
    return (remaining) async {
      final tracks = <Track>[];
      final pages = <String>{};
      String? nextPage = firstPage;
      while (nextPage != null && tracks.length < remaining) {
        if (!pages.add(nextPage)) {
          throw const PlaybackFailure(
            'YouTube Music repeated a playlist page.',
          );
        }
        final page = await repository.browseCollection(
          browseId,
          nextPage: nextPage,
          account: account,
        );
        tracks.addAll(page.sections.expand((section) => section.tracks));
        nextPage = page.nextPage;
      }
      return tracks;
    };
  }

  Widget _buildAlbum(BuildContext context) {
    final collection = widget.collection;
    final header = _albumHeader;
    final browseId = header?.canonicalBrowseId ?? collection.browseId;
    final playlistId =
        header?.playlistId ??
        (browseId.startsWith('VLOLAK5uy_') ? browseId.substring(2) : null);
    final artist =
        header?.artist ??
        _albumTracks.firstOrNull?.artistName ??
        collection.subtitle?.split(' • ').firstOrNull;
    final artistId = header?.artistId;
    final AlbumFavorite album = (
      identity: (source: AlbumSource.youtube, id: playlistId ?? browseId),
      browseId: browseId,
      title: header?.title ?? collection.title,
      artist: artist,
      year: header?.year,
      artworkPath: null,
      artworkUrl: header?.artworkUrl ?? collection.artworkUrl,
    );
    return AlbumDetailView(
      album: album,
      tracks: _albumTracks,
      loadTracksForQueue: _nextPage == null ? null : _loadAllTracks,
      downloadAction: _albumTracks.isEmpty && _nextPage == null
          ? null
          : CollectionDownloadButton(
              collection: DownloadCollection.album(album),
              visibleTracks: _albumTracks,
              loadTracks: _loadAllTracks,
              compact: true,
            ),
      onArtist: artist == null || artistId == null
          ? null
          : () => openYouTubeMusicCollection(context, (
              browseId: artistId,
              category: YouTubeMusicCategory.artists,
              title: artist,
              subtitle: null,
              artworkUrl: null,
            ), account: widget.account),
      saveTracks: ref.read(youtubeMusicRepositoryProvider).saveTracks,
      footer: _footer(isEmpty: _albumTracks.isEmpty),
      canFavorite: _albumLoaded,
      libraryAction: !_albumLoaded
          ? null
          : _CollectionLibraryButton(
              collection: (
                browseId: browseId,
                category: collection.category,
                title: header?.title ?? collection.title,
                subtitle: artist ?? collection.subtitle,
                artworkUrl: header?.artworkUrl ?? collection.artworkUrl,
              ),
              albumPlaylistId: playlistId,
              compact: true,
            ),
    );
  }

  bool get _artistAccountIsCurrent {
    final account = widget.account;
    return account == null ||
        identical(ref.read(activeYouTubeMusicAccountProvider), account);
  }

  Future<void> _playArtistTracks(
    List<Track> tracks,
    int index, {
    bool shuffle = false,
    bool collection = false,
  }) async {
    final request = ++_artistPlayRequest;
    try {
      await ref.read(youtubeMusicRepositoryProvider).saveTracks(tracks);
      if (!mounted ||
          request != _artistPlayRequest ||
          !_artistAccountIsCurrent) {
        return;
      }
      final playback = ref.read(playbackRepositoryProvider);
      if (shuffle ||
          (collection && ref.read(jamControllerProvider)?.joined == true)) {
        await playback.playCollection(
          tracks,
          startIndex: index,
          shuffle: shuffle,
        );
      } else {
        await playback.playTrack(
          tracks[index],
          queue: tracks,
          queueIndex: index,
        );
      }
    } catch (error) {
      if (mounted && request == _artistPlayRequest && _artistAccountIsCurrent) {
        await showArtistError(context, youtubeMusicErrorMessage(error));
      }
    }
  }

  Future<void> _artistTrackOptions(
    BuildContext origin,
    List<Track> tracks,
    int index,
  ) async {
    final track = tracks[index];
    try {
      await ref.read(youtubeMusicRepositoryProvider).saveTracks([track]);
      if (!mounted || !origin.mounted || !_artistAccountIsCurrent) return;
      await showTrackActionSheet(
        context: origin,
        track: track,
        ref: ref,
        trackContext: TrackActionContext.search,
        onPlay: () => _playArtistTracks(tracks, index),
      );
    } catch (error) {
      if (origin.mounted && mounted && _artistAccountIsCurrent) {
        await showArtistError(origin, youtubeMusicErrorMessage(error));
      }
    }
  }

  Widget _buildArtist() {
    final collection = widget.collection;
    final queue = {
      for (final section in _sections)
        for (final track in section.tracks) track.id: track,
    }.values.toList();
    final firstSongSection = _sections.indexWhere(
      (section) => section.tracks.isNotEmpty,
    );
    return ArtistDetailView(
      name: collection.title,
      artworkUrl: collection.artworkUrl,
      summary: collection.subtitle,
      sourceUrl: Uri.https(
        'music.youtube.com',
        '/browse/${collection.browseId}',
      ),
      onPlay: queue.isEmpty
          ? null
          : () => _playArtistTracks(queue, 0, collection: true),
      onShuffle: queue.isEmpty
          ? null
          : () => _playArtistTracks(queue, 0, shuffle: true),
      slivers: [
        SliverToBoxAdapter(
          child: Center(
            child: _CollectionLibraryButton(collection: collection),
          ),
        ),
        for (final (index, section) in _sections.indexed)
          ..._artistSection(section, primarySongs: index == firstSongSection),
        SliverToBoxAdapter(child: _footer(isEmpty: _sections.isEmpty)),
      ],
    );
  }

  List<Widget> _artistSection(
    YouTubeMusicSection section, {
    required bool primarySongs,
  }) {
    final tracks = section.tracks;
    final collections = section.collections;
    final preview =
        primarySongs &&
        !_showAllArtistSongs &&
        tracks.length > artistSongPreviewCount;
    final title = section.title.trim();
    final showTopSongs =
        primarySongs && (title.isEmpty || title.toLowerCase() == 'songs');
    return [
      if (title.isNotEmpty || showTopSongs)
        SliverToBoxAdapter(
          child: HomeSectionHeader(
            title: showTopSongs ? 'Top Songs' : title,
            minimumActionSize: const Size.square(44),
            onSeeAll: preview
                ? () => setState(() => _showAllArtistSongs = true)
                : null,
          ),
        ),
      if (tracks.isNotEmpty)
        ArtistTrackSliver(
          tracks: tracks,
          limit: preview ? artistSongPreviewCount : null,
          onPlay: (index) => _playArtistTracks(tracks, index),
          onMore: (context, index) =>
              _artistTrackOptions(context, tracks, index),
        ),
      if (collections.isNotEmpty)
        ArtistCollectionGrid(
          itemCount: collections.length,
          itemBuilder: (context, index) {
            final item = collections[index];
            return ArtistCollectionCard(
              title: item.title,
              subtitle: item.subtitle,
              artworkUrl: item.artworkUrl,
              onTap: () => openYouTubeMusicCollection(
                context,
                item,
                account: widget.account,
              ),
            );
          },
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final account = widget.account;
    if (account != null &&
        !identical(ref.watch(activeYouTubeMusicAccountProvider), account)) {
      return const CupertinoPageScaffold(
        navigationBar: CupertinoNavigationBar(middle: Text('YouTube Music')),
        child: SafeArea(
          child: EmptyState(
            icon: CupertinoIcons.person_crop_circle,
            title: 'The YouTube Music account changed',
          ),
        ),
      );
    }
    final collection = widget.collection;
    if (collection.category == YouTubeMusicCategory.albums) {
      // Resolve the release identity before reading or writing its favourite.
      if (_loading && !_albumLoaded) {
        return const CupertinoPageScaffold(
          navigationBar: CupertinoNavigationBar(previousPageTitle: 'Albums'),
          child: Center(child: CupertinoActivityIndicator()),
        );
      }
      return _buildAlbum(context);
    }
    if (collection.category == YouTubeMusicCategory.artists) {
      return _buildArtist();
    }
    final tracks = _sections.expand((section) => section.tracks).toList();
    return CupertinoPageScaffold(
      navigationBar: CupertinoNavigationBar(
        middle: Text(collection.title, overflow: TextOverflow.ellipsis),
        trailing: tracks.isEmpty && _nextPage == null
            ? null
            : CollectionDownloadButton(
                collection: DownloadCollection(
                  id: 'playlist:youtube:${collection.browseId}',
                  title: collection.title,
                  artworkUrl: collection.artworkUrl,
                ),
                visibleTracks: tracks,
                loadTracks: _loadAllTracks,
                compact: true,
              ),
      ),
      child: SafeArea(
        child: CustomScrollView(
          slivers: [
            if (_sections.isNotEmpty)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: Column(
                    children: [
                      AlbumArtwork(
                        artworkUrl: collection.artworkUrl,
                        title: collection.title,
                        size: 164,
                        borderRadius: AppRadii.card,
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        collection.title,
                        textAlign: TextAlign.center,
                        style: CupertinoTheme.of(context)
                            .textTheme
                            .navLargeTitleTextStyle,
                      ),
                      if (collection.subtitle case final subtitle?)
                        Text(subtitle, textAlign: TextAlign.center),
                      _CollectionLibraryButton(collection: collection),
                    ],
                  ),
                ),
              ),
            YouTubeMusicTrackSliver(
              tracks: tracks,
              showPlayButton: true,
              loadMoreForJam: _playlistContinuationForJam(),
              queueAction: tracks.isEmpty && _nextPage == null
                  ? null
                  : CollectionQueueButton(
                      tracks: tracks,
                      loadTracks: _nextPage == null ? null : _loadAllTracks,
                    ),
            ),
            SliverToBoxAdapter(child: _footer(isEmpty: _sections.isEmpty)),
            const SliverToBoxAdapter(child: SizedBox(height: 120)),
          ],
        ).withTrackSelection(),
      ),
    );
  }
}

class _CollectionLibraryButton extends ConsumerStatefulWidget {
  const _CollectionLibraryButton({
    required this.collection,
    this.albumPlaylistId,
    this.compact = false,
  });

  final YouTubeMusicCollection collection;
  final String? albumPlaylistId;
  final bool compact;

  @override
  ConsumerState<_CollectionLibraryButton> createState() =>
      _CollectionLibraryButtonState();
}

class _CollectionLibraryButtonState
    extends ConsumerState<_CollectionLibraryButton> {
  bool _saving = false;

  Future<void> _setSaved(bool saved) async {
    setState(() => _saving = true);
    try {
      await ref.read(updateYouTubeCollectionProvider)(
        widget.collection,
        saved: saved,
        albumPlaylistId: widget.albumPlaylistId,
      );
    } catch (error) {
      if (!mounted) return;
      await showCupertinoDialog<void>(
        context: context,
        builder: (context) => CupertinoAlertDialog(
          title: Text(
            saved
                ? 'Could Not Add to Library'
                : 'Could Not Remove from Library',
          ),
          content: Text(youtubeMusicErrorMessage(error)),
          actions: [
            CupertinoDialogAction(
              onPressed: () => Navigator.pop(context),
              child: const Text('OK'),
            ),
          ],
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = savedYouTubeCollectionsProvider(
      widget.collection.category,
    );
    final entries = ref.watch(provider);
    final saved =
        entries.value?.any(
          (entry) => matchesSavedYouTubeCollection(
            entry,
            widget.collection,
            albumPlaylistId: widget.albumPlaylistId,
          ),
        ) ??
        false;
    final label = entries.hasError
        ? 'Reload library state'
        : saved
        ? 'Remove from Library'
        : 'Add to Library';
    final icon = Icon(
      entries.hasError
          ? CupertinoIcons.refresh
          : saved
          ? CupertinoIcons.check_mark
          : CupertinoIcons.plus,
      size: widget.compact ? 20 : 18,
    );
    return CupertinoButton(
      minimumSize: const Size.square(44),
      padding: widget.compact ? EdgeInsets.zero : null,
      onPressed: _saving || entries.isLoading
          ? null
          : entries.hasError
          ? () => ref.invalidate(provider)
          : () => _setSaved(!saved),
      child: _saving || entries.isLoading
          ? const CupertinoActivityIndicator()
          : Semantics(
              label: label,
              excludeSemantics: true,
              child: widget.compact
                  ? icon
                  : Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        icon,
                        const SizedBox(width: 6),
                        Text(
                          entries.hasError
                              ? 'Retry Library'
                              : saved
                              ? 'In Library'
                              : label,
                        ),
                      ],
                    ),
            ),
    );
  }
}
